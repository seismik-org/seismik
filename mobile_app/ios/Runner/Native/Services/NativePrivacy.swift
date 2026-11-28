import Combine
import CoreLocation
import Foundation
import SwiftUI
import UIKit

/// Local permission cache never turns legacy defaults into a new authorization.
enum NativePrivacyAccess {
    static let version = "2026-11-26.1"
    static let modeKey = "seismik.privacy.mode"
    static let versionKey = "seismik.privacy.version"
    static let deadlineKey = "seismik.privacy.parental_deadline"
    static let purposesKey = "seismik.privacy.parental_purposes"
    static let credentialKey = "seismik.privacy.parental_credential"
    static let inviteKey = "seismik.privacy.guardian_url"
    static let sensorVersionKey = "seismik.privacy.sensor_version"
    static let disclosure = "La detección colaborativa es voluntaria. Lee el acelerómetro y envía a Seismik resúmenes de sacudidas candidatas, hora, ubicación e identificador de instalación. No envía lecturas crudas continuamente. El modo en segundo plano también funciona con la pantalla apagada, muestra una notificación permanente y consume batería y datos. Puedes desactivar cada modo en Ajustes; hacerlo no desactiva las alertas sísmicas."

    static func isAuthorized(defaults: UserDefaults = .standard, now: Date = Date()) -> Bool {
        guard defaults.string(forKey: versionKey) == version else { return false }
        if defaults.string(forKey: modeKey) == "adult" { return true }
        return defaults.string(forKey: modeKey) == "parental"
            && defaults.double(forKey: deadlineKey) > now.timeIntervalSince1970
            && (defaults.stringArray(forKey: purposesKey) ?? []).contains("basic_registration")
    }

    static func permits(_ purpose: String, defaults: UserDefaults = .standard) -> Bool {
        guard isAuthorized(defaults: defaults) else { return false }
        return defaults.string(forKey: modeKey) == "adult"
            || (defaults.stringArray(forKey: purposesKey) ?? []).contains(purpose)
    }

    static func coordinate(_ value: Double, defaults: UserDefaults = .standard) -> Double {
        if defaults.string(forKey: modeKey) == "parental" && !permits("precise_location", defaults: defaults) {
            return (value * 100).rounded() / 100
        }
        return value
    }

    static func limitedBody(_ body: Data) throws -> Data {
        guard UserDefaults.standard.string(forKey: modeKey) == "parental", !permits("precise_location") else { return body }
        guard var object = try JSONSerialization.jsonObject(with: body) as? [String: Any] else { return body }
        for name in ["lat", "lon", "latitude", "longitude"] {
            if let number = object[name] as? Double { object[name] = coordinate(number) }
        }
        if object["precise_location_consent"] != nil { object["precise_location_consent"] = false }
        if object["precision"] != nil { object["precision"] = "approximate" }
        if let location = object["location"] as? [String: Any] {
            let nested = try JSONSerialization.data(withJSONObject: location)
            object["location"] = try JSONSerialization.jsonObject(with: limitedBody(nested))
        }
        return try JSONSerialization.data(withJSONObject: object)
    }
}

@MainActor
final class NativePrivacyModel: ObservableObject {
    @Published var allowed = false
    @Published var busy = false
    @Published var notice: String?
    @Published var guardianURL: URL?
    @Published var publicEvents: [String] = []
    private var credential: String?
    private var checked = false
    private let base = URL(string: "https://api.seismik.org")!

    func restore() async {
        if !checked {
            checked = true
            if UserDefaults.standard.string(forKey: NativePrivacyAccess.modeKey) == "adult" {
                allowed = NativePrivacyAccess.isAuthorized()
                return
            }
            credential = try? KeychainStore.shared.string(for: NativePrivacyAccess.credentialKey)
            if let saved = try? KeychainStore.shared.string(for: NativePrivacyAccess.inviteKey) { guardianURL = URL(string: saved) }
        }
        if credential != nil { await checkParent() }
    }

    func chooseAdult() {
        let defaults = UserDefaults.standard
        defaults.set("adult", forKey: NativePrivacyAccess.modeKey)
        defaults.set(NativePrivacyAccess.version, forKey: NativePrivacyAccess.versionKey)
        defaults.set(Date().timeIntervalSince1970, forKey: "seismik.privacy.declared_at")
        defaults.removeObject(forKey: NativePrivacyAccess.purposesKey)
        defaults.removeObject(forKey: NativePrivacyAccess.deadlineKey)
        credential = nil
        guardianURL = nil
        try? KeychainStore.shared.remove(NativePrivacyAccess.credentialKey)
        try? KeychainStore.shared.remove(NativePrivacyAccess.inviteKey)
        allowed = true
    }

    func requestParent(ageBand: String) async {
        guard ["under_13", "13_17"].contains(ageBand), !busy else { return }
        busy = true
        defer { busy = false }
        do {
            var request = URLRequest(url: base.appendingPathComponent("v1/privacy/parental/requests"))
            request.httpMethod = "POST"
            request.timeoutInterval = 15
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: ["age_band": ageBand])
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200,
                  let result = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let secret = result["child_credential"] as? String,
                  let link = result["guardian_url"] as? String,
                  let url = URL(string: link), url.scheme == "https", url.host == "myaccount.seismik.org" else {
                throw URLError(.badServerResponse)
            }
            try KeychainStore.shared.set(secret, for: NativePrivacyAccess.credentialKey)
            try KeychainStore.shared.set(link, for: NativePrivacyAccess.inviteKey)
            credential = secret
            guardianURL = url
            notice = "Tu representante debe abrir el enlace en su propia cuenta. Las funciones personales esperan la comprobación de Seismik."
        } catch { notice = "No se pudo preparar la solicitud. Puedes seguir consultando información pública." }
    }

    func checkParent() async {
        guard let credential, !busy else { return }
        busy = true
        defer { busy = false }
        do {
            var request = URLRequest(url: base.appendingPathComponent("v1/privacy/parental/status"))
            request.timeoutInterval = 12
            request.setValue(credential, forHTTPHeaderField: "X-Seismik-Parental-Authorization")
            let (data, response) = try await URLSession.shared.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode
            if status == 403 || status == 404 { restrict(); notice = "La autorización ya no está disponible. Solicita otra a tu representante."; return }
            guard status == 200, let result = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let state = result["state"] as? String else { throw URLError(.badServerResponse) }
            guard state == "approved", let purposes = result["purposes"] as? [String],
                  purposes.contains("basic_registration"), let seconds = result["expires_in_seconds"] as? Double, seconds > 0 else {
                restrict()
                notice = "Autorización pendiente, retirada o no aprobada. Puedes consultar información pública."
                return
            }
            let defaults = UserDefaults.standard
            defaults.set("parental", forKey: NativePrivacyAccess.modeKey)
            defaults.set(NativePrivacyAccess.version, forKey: NativePrivacyAccess.versionKey)
            defaults.set(purposes, forKey: NativePrivacyAccess.purposesKey)
            defaults.set(Date().addingTimeInterval(seconds).timeIntervalSince1970, forKey: NativePrivacyAccess.deadlineKey)
            allowed = true
            notice = nil
        } catch {
            // A failed refresh may not extend the last server-verified deadline.
            allowed = allowed && NativePrivacyAccess.isAuthorized()
            if !allowed { MotionDetector.shared.stop(); LocationManager.shared.stopUpdating() }
            notice = "No se pudo comprobar la autorización. No se habilitan funciones nuevas sin confirmarla."
        }
    }

    private func restrict() {
        UserDefaults.standard.removeObject(forKey: NativePrivacyAccess.deadlineKey)
        UserDefaults.standard.set(false, forKey: "seismik.crowdsourcing_enabled")
        allowed = false
        MotionDetector.shared.stop()
        LocationManager.shared.stopUpdating()
        UIApplication.shared.unregisterForRemoteNotifications()
    }

    func catalogue() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do {
            let (data, response) = try await URLSession.shared.data(from: base.appendingPathComponent("v1/public/showcase-events"))
            guard (response as? HTTPURLResponse)?.statusCode == 200,
                  let result = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw URLError(.badServerResponse) }
            publicEvents = (result["events"] as? [[String: Any]] ?? []).prefix(20).map {
                "\($0["place"] ?? $0["title"] ?? "Reporte sísmico") · M \($0["magnitude"] ?? "—")"
            }
        } catch { notice = "El catálogo público no está disponible ahora. Consulta las fuentes oficiales." }
    }
}

struct NativePrivacyEntry: View {
    @StateObject private var privacy = NativePrivacyModel()
    @State private var age = ""
    @State private var informed = false
    @Environment(\.scenePhase) private var phase

    var body: some View {
        Group {
            if privacy.allowed {
                SeismikNativeAppRoot()
                    .onAppear { UIApplication.shared.registerForRemoteNotifications() }
            } else {
                NavigationView {
                    Form {
                        Section {
                            Text("Elige cómo quieres usar Seismik").font(.title2.bold())
                            Text("Puedes consultar información pública sin cuenta, ubicación, notificaciones ni sensores. Las funciones personales requieren una decisión informada.")
                            Button("Consultar sismos públicos") { Task { await privacy.catalogue() } }.disabled(privacy.busy)
                            ForEach(Array(privacy.publicEvents.enumerated()), id: \.offset) { _, text in Text(text) }
                            Link("Fuentes oficiales y portal", destination: URL(string: "https://seismik.org/")!)
                        }
                        Section("Funciones personales") {
                            Picker("Franja de edad", selection: $age) {
                                Text("Selecciona").tag("")
                                Text("Tengo 18 años o más").tag("adult")
                                Text("Tengo de 13 a 17 años").tag("13_17")
                                Text("Tengo menos de 13 años").tag("under_13")
                            }
                            if age == "adult" {
                                Toggle("Declaro ser mayor de edad y haber leído cómo se usan mis datos para registro, alertas y las funciones que elija. Los sensores opcionales seguirán apagados.", isOn: $informed)
                                Button("Continuar con funciones personales") { privacy.chooseAdult() }.disabled(!informed)
                            } else if !age.isEmpty {
                                Text("Tu representante debe autorizar las funciones por separado. Seismik comprobará identidad y representación antes de habilitarlas; un correo o una casilla no bastan.")
                                Button("Preparar autorización parental") { Task { await privacy.requestParent(ageBand: age) } }.disabled(privacy.busy)
                            }
                            if let link = privacy.guardianURL {
                                Button("Copiar enlace para mi representante") {
                                    UIPasteboard.general.string = link.absoluteString
                                    privacy.notice = "Enlace copiado. Compártelo únicamente con tu representante."
                                }
                                Button("Comprobar autorización") { Task { await privacy.checkParent() } }.disabled(privacy.busy)
                            }
                            Link("Política de privacidad", destination: URL(string: "https://seismik.org/terms-of-privacy/")!)
                            Link("Consultas y solicitudes PQRS", destination: URL(string: "https://pqrs.seismik.org/")!)
                        }
                        if let notice = privacy.notice { Section { Text(notice).foregroundStyle(.secondary) } }
                        if privacy.busy { ProgressView() }
                    }.navigationTitle("Seismik")
                }.navigationViewStyle(.stack)
            }
        }
        .task {
            await privacy.restore()
            while !Task.isCancelled {
                do { try await Task.sleep(nanoseconds: 60_000_000_000) } catch { return }
                if phase == .active && UserDefaults.standard.string(forKey: NativePrivacyAccess.modeKey) == "parental" { await privacy.checkParent() }
            }
        }
        .onChange(of: phase) { next in
            if next == .active { Task { await privacy.restore() } }
            if next == .background { MotionDetector.shared.stop() }
        }
    }
}
