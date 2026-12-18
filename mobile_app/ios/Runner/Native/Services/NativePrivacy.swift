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
    /// Marca local (Keychain) de que en este teléfono alguien se declaró menor. No sale del dispositivo.
    static let declaredMinorKey = "seismik.privacy.declared_minor"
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
    static let shared = NativePrivacyModel()
    @Published var allowed = false
    /// Abre la hoja «Funciones personales» desde cualquier pestaña.
    @Published var showAccess = false
    /// Último estado conocido de la solicitud al representante.
    @Published var parentState: String?
    var waitingForGuardian: Bool { !allowed && guardianURL != nil }
    /// Quien se declaró menor en este teléfono no puede cambiar a «adulto» tocando otra opción.
    @Published var declaredMinor = (try? KeychainStore.shared.string(for: NativePrivacyAccess.declaredMinorKey)) != nil
    @Published var busy = false
    @Published var notice: String?
    @Published var guardianURL: URL?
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
        guard !declaredMinor else { return }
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
        try? KeychainStore.shared.set("1", for: NativePrivacyAccess.declaredMinorKey)
        declaredMinor = true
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
            parentState = "awaiting_guardian"
            notice = nil
        } catch { notice = "No se pudo preparar la solicitud. Inténtalo de nuevo en unos minutos." }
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
            parentState = state
            guard state == "approved", let purposes = result["purposes"] as? [String],
                  purposes.contains("basic_registration"), let seconds = result["expires_in_seconds"] as? Double, seconds > 0 else {
                restrict()
                notice = nil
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
}

func parentStateLabel(_ state: String?) -> String {
    switch state {
    case "awaiting_guardian": return "Esperando a tu representante"
    case "pending_review": return "Tu representante debe verificar su identidad"
    case "approved": return "Autorizada"
    case "revoked": return "Retirada"
    case "rejected": return "No aprobada"
    default: return "Sin confirmar"
    }
}

/// Raíz de la app. Ya no hay una pantalla previa: la app se ve completa con los sismos
/// públicos y lo personal (alertas en este iPhone, reportes, Familia, sensores y
/// ubicación) queda apagado hasta que la persona lo activa.
struct NativePrivacyEntry: View {
    @ObservedObject private var privacy = NativePrivacyModel.shared
    @Environment(\.scenePhase) private var phase

    var body: some View {
        SeismikNativeAppRoot()
            .sheet(isPresented: $privacy.showAccess) { PersonalAccessView() }
            .task {
                await privacy.restore()
                if privacy.allowed { UIApplication.shared.registerForRemoteNotifications() }
                while !Task.isCancelled {
                    do { try await Task.sleep(nanoseconds: 60_000_000_000) } catch { return }
                    if phase == .active && UserDefaults.standard.string(forKey: NativePrivacyAccess.modeKey) == "parental" { await privacy.checkParent() }
                }
            }
            .onChange(of: privacy.allowed) { allowed in
                guard allowed else { return }
                // Recién activado: ahora sí se registran las alertas y se piden los permisos.
                try? SeismikFirebaseRuntime.prepare()
                UIApplication.shared.registerForRemoteNotifications()
                Task {
                    await SeismikState.shared.updateRegistration()
                    await SeismikState.shared.evaluatePermissionsOnboarding()
                    await SeismikState.shared.refreshData()
                }
            }
            .onChange(of: phase) { next in
                if next == .active { Task { await privacy.restore() } }
                if next == .background { MotionDetector.shared.stop() }
            }
    }
}

/// Franja superior mientras lo personal está apagado. Toda ella abre la hoja de activación.
struct PersonalAccessBanner: View {
    @ObservedObject private var privacy = NativePrivacyModel.shared

    var body: some View {
        Button { privacy.showAccess = true } label: {
            HStack(spacing: 12) {
                Image(systemName: privacy.waitingForGuardian ? "hourglass" : "bell.badge")
                    .font(.system(size: 20, weight: .semibold))
                VStack(alignment: .leading, spacing: 2) {
                    Text(privacy.waitingForGuardian ? "Esperando la autorización" : "Activa alertas y funciones personales")
                        .font(.subheadline.weight(.semibold))
                    Text(privacy.waitingForGuardian ? "Toca para ver el estado de la solicitud" : "Alertas en este iPhone, reportes y Familia")
                        .font(.caption)
                        .opacity(0.9)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
            }
            .foregroundColor(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(Color.accentColor)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Abre la activación de las funciones personales")
    }
}

/// Lo que ve una pestaña personal mientras no está activada: explicación y un único botón.
struct PersonalLockedView: View {
    let title: String
    let systemImage: String
    let message: String
    @ObservedObject private var privacy = NativePrivacyModel.shared

    var body: some View {
        NavigationView {
            VStack(spacing: 16) {
                Spacer()
                Image(systemName: systemImage)
                    .font(.system(size: 44, weight: .regular))
                    .foregroundColor(.secondary)
                Text(title).font(.title2.bold())
                Text(message)
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                Button {
                    privacy.showAccess = true
                } label: {
                    Text(privacy.waitingForGuardian ? "Ver la autorización" : "Activar funciones personales")
                        .font(.headline)
                        .frame(maxWidth: 320)
                        .padding(.vertical, 14)
                        .background(Color.accentColor)
                        .foregroundColor(.white)
                        .cornerRadius(14)
                }
                .padding(.top, 8)
                Spacer()
                Spacer()
            }
            .frame(maxWidth: .infinity)
            .navigationTitle(title)
        }
        .navigationViewStyle(.stack)
    }
}

/// Hoja «Funciones personales»: elección de edad y consentimiento con controles reales;
/// las explicaciones van como notas al pie de cada sección, no como filas.
struct PersonalAccessView: View {
    @ObservedObject private var privacy = NativePrivacyModel.shared
    @Environment(\.dismiss) private var dismiss
    @State private var age = ""
    @State private var informed = false

    private let ages: [(String, String)] = [
        ("adult", "Tengo 18 años o más"),
        ("13_17", "Tengo de 13 a 17 años"),
        ("under_13", "Tengo menos de 13 años"),
    ]

    var body: some View {
        NavigationView {
            Form {
                if privacy.allowed {
                    Section(footer: Text("Puedes revisar o eliminar tus datos en myaccount.seismik.org.")) {
                        Label(UserDefaults.standard.string(forKey: NativePrivacyAccess.modeKey) == "adult" ? "Activadas" : "Autorizadas por tu representante",
                              systemImage: "checkmark.seal.fill")
                            .foregroundColor(.green)
                    }
                } else if let link = privacy.guardianURL {
                    Section(header: Text("Solicitud a tu representante"),
                            footer: Text(privacy.notice ?? "El enlace sirve una sola vez y vence en 7 días. Compártelo solo con tu madre, padre o representante legal.")) {
                        HStack {
                            Text("Estado")
                            Spacer()
                            Text(parentStateLabel(privacy.parentState)).foregroundColor(.secondary)
                        }
                        Button {
                            UIPasteboard.general.string = link.absoluteString
                            privacy.notice = "Enlace copiado. Compártelo únicamente con tu representante."
                        } label: { Label("Copiar enlace para mi representante", systemImage: "doc.on.doc") }
                        Button {
                            Task { await privacy.checkParent() }
                        } label: {
                            HStack {
                                Label("Comprobar autorización", systemImage: "arrow.clockwise")
                                if privacy.busy { Spacer(); ProgressView() }
                            }
                        }
                        .disabled(privacy.busy)
                    }
                } else {
                    Section(header: Text("Tu edad"),
                            footer: Text(privacy.declaredMinor
                                ? "Indicaste que eres menor en este teléfono, así que solo se ofrece la autorización de tu representante. Si te equivocaste, escríbenos desde «Consultas y solicitudes (PQRS)»."
                                : "Puedes ver los últimos sismos sin activar nada. Para recibir alertas en este iPhone, enviar reportes o usar Familia, Seismik usa identificadores del teléfono, tu ubicación si la permites y proveedores para enviarte los avisos. Los sensores siguen apagados hasta que los actives.")) {
                        ForEach(ages.filter { !(privacy.declaredMinor && $0.0 == "adult") }, id: \.0) { option in
                            Button {
                                age = option.0
                                informed = false
                            } label: {
                                HStack {
                                    Text(option.1).foregroundColor(.primary)
                                    Spacer()
                                    if age == option.0 { Image(systemName: "checkmark").foregroundColor(.accentColor) }
                                }
                            }
                        }
                    }
                    if age == "adult" {
                        Section(footer: Text("Esta declaración no es una verificación de identidad. Si la información de edad de tu iPhone indica otra cosa, te pediremos confirmarla.")) {
                            Toggle("Tengo 18 años o más y autorizo los usos personales descritos", isOn: $informed)
                        }
                        Section {
                            Button {
                                privacy.chooseAdult()
                                dismiss()
                            } label: {
                                Text("Activar funciones personales").frame(maxWidth: .infinity).font(.headline)
                            }
                            .disabled(!informed)
                        }
                    } else if !age.isEmpty {
                        Section(footer: Text(privacy.notice ?? "Tu madre, padre o representante legal debe autorizar las funciones y verificar su identidad. Mientras tanto puedes ver los sismos públicos.")) {
                            Button {
                                Task { await privacy.requestParent(ageBand: age) }
                            } label: {
                                HStack {
                                    Text("Pedir autorización a mi representante").font(.headline)
                                    if privacy.busy { Spacer(); ProgressView() }
                                }
                            }
                            .disabled(privacy.busy)
                        }
                    }
                }
                Section {
                    Link(destination: URL(string: "https://seismik.org/terms-of-privacy/")!) {
                        Label("Privacidad y tus derechos", systemImage: "lock.shield")
                    }
                    Link(destination: URL(string: "https://pqrs.seismik.org/")!) {
                        Label("Consultas y solicitudes (PQRS)", systemImage: "envelope")
                    }
                }
            }
            .navigationTitle("Funciones personales")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Listo") { dismiss() } }
            }
        }
        .navigationViewStyle(.stack)
    }
}
