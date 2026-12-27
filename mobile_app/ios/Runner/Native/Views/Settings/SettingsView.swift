import AuthenticationServices
import CoreLocation
import MapKit
import SwiftUI
import MessageUI
import CryptoKit
import UIKit
import UserNotifications

private struct FamilyMessageLocalCopy: Codable {
    var pending: [PendingFamilyMessage] = []
    var received: [FamilyChatMessage] = []
}

/// Texto y pendientes en el llavero del dispositivo, separados por cuenta y círculo.
private struct FamilyMessagesNativeView: View {
    let uid: String
    let circleId: String
    let senderId: String
    let members: [FamilyMember]
    @State private var recipient = ""
    @Environment(\.scenePhase) private var scenePhase
    @State private var copy = FamilyMessageLocalCopy()
    @State private var draft = ""
    @State private var busy = false
    @State private var notice: String?
    @State private var showSMS = false
    @State private var isVisible = false

    private var storageKey: String {
        "family.messages." + SHA256.hash(data: Data((uid + ":" + circleId + (recipient.isEmpty ? "" : ":private:" + recipient)).utf8)).map { String(format: "%02x", $0) }.joined()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Picker("Conversación", selection: $recipient) {
                Text("Todo el círculo").tag("")
                ForEach(members.filter { !$0.isYou && $0.memberId != nil }) { member in
                    Text("Privado · " + member.displayName).tag(member.memberId!)
                }
            }.disabled(busy)
            .onChange(of: recipient) { _ in
                copy = FamilyMessageLocalCopy()
                draft = ""
                loadCopy()
                Task { await sync() }
            }
            if !recipient.isEmpty {
                HStack {
                    Button("Bloquear mensajes") { Task { await setBlocked(true) } }.disabled(busy)
                    Button("Permitir mensajes") { Task { await setBlocked(false) } }.disabled(busy)
                }
                Text("Los privados solo se consultan entre sus participantes. Bloquear no oculta los avisos de seguridad familiares.").font(.caption)
            }
            Text("Texto ligero por Internet. Si falla la conexión, queda pendiente en este iPhone. No cambia tu estado de seguridad.")
                .font(.caption).foregroundColor(.secondary)
            ForEach(copy.received) { item in
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.isYou ? "Tú · recibido por Seismik" : item.displayName).font(.caption.bold())
                    Text(item.text).textSelection(.enabled)
                }
            }
            ForEach(copy.pending) { item in
                HStack(alignment: .top) {
                    VStack(alignment: .leading) {
                        Text(item.text)
                        Text("Pendiente · aún no recibido por Seismik").font(.caption).foregroundColor(.secondary)
                    }
                    Spacer()
                    Button { copy.pending.removeAll { $0.messageId == item.messageId }; saveCopy() } label: { Image(systemName: "xmark.circle") }
                        .disabled(busy).accessibilityLabel("Cancelar envío pendiente")
                }
            }
            if copy.received.isEmpty && copy.pending.isEmpty { Text("Todavía no hay mensajes.").foregroundColor(.secondary) }
            if let notice { Text(notice).font(.caption).foregroundColor(.secondary) }
            ForEach(["Voy al punto de encuentro", "No puedo llamar", "Escríbeme cuando puedas"], id: \.self) { text in
                Button(text) { Task { await enqueue(text) } }.disabled(busy)
            }
            Text("Mensaje para tu familia").font(.caption).foregroundColor(.secondary)
            TextEditor(text: $draft)
                .frame(minHeight: 64, maxHeight: 100).disabled(busy)
                .accessibilityLabel("Mensaje para tu familia")
                .onChange(of: draft) { value in draft = String(value.prefix(280)) }
            Text("\(draft.count)/280").font(.caption).foregroundColor(.secondary)
            HStack {
                Button { Task { await enqueue(draft) } } label: { Label("Enviar", systemImage: "paperplane.fill") }
                    .buttonStyle(.borderedProminent).disabled(busy || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Button(busy ? "Sincronizando…" : "Reintentar") { Task { await sync() } }.disabled(busy)
            }
            Button {
                if MFMessageComposeViewController.canSendText() { showSMS = true }
                else { notice = "Este dispositivo no tiene SMS disponible. Comprueba la SIM y la cobertura móvil." }
            } label: { Label("Usar SMS del teléfono", systemImage: "message") }
            Text("Se muestran los últimos 50 mensajes; en el servidor vencen en 24 horas. Recibido por Seismik no significa leído. Los mensajes se actualizan al abrir Familia. Sin Internet no llegan mensajes nuevos. SMS requiere cobertura móvil, puede tener coste y tú confirmas el envío.")
                .font(.caption).foregroundColor(.secondary)
        }
        .buttonStyle(.borderless)
        .sheet(isPresented: $showSMS) {
            FamilySMSComposer(messageBody: draft.isEmpty ? "Soy tu familiar. Escríbeme cuando puedas. — Seismik" : draft)
        }
        .task {
            isVisible = true
            loadCopy()
            await sync()
            while !Task.isCancelled {
                do { try await Task.sleep(nanoseconds: 30_000_000_000) } catch { return }
                if scenePhase == .active && isVisible { await sync() }
            }
        }
        .onDisappear { isVisible = false }
        .onChange(of: scenePhase) { phase in if phase == .active && isVisible { Task { await sync() } } }
    }

    private func loadCopy() {
        do {
            if let raw = try KeychainStore.shared.string(for: storageKey), let data = Data(base64Encoded: raw) {
                copy = try JSONDecoder().decode(FamilyMessageLocalCopy.self, from: data)
                copy.received.removeAll { item in
                    let normalized = item.expiresAt.replacingOccurrences(of: "\\.[0-9]+", with: "", options: .regularExpression)
                    return (ISO8601DateFormatter().date(from: normalized) ?? .distantPast) <= Date()
                }
            }
        } catch { notice = "No se pudo leer la copia guardada." }
    }

    @discardableResult private func saveCopy() -> Bool {
        do {
            let data = try JSONEncoder().encode(copy)
            try KeychainStore.shared.set(data.base64EncodedString(), for: storageKey)
            return true
        } catch { notice = "No se pudo guardar en este iPhone. No cierres la app hasta resolverlo."; return false }
    }

    private func enqueue(_ text: String) async {
        guard !busy, SeismikState.shared.account?.uid == uid else { return }
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, value.count <= 280, copy.pending.count < 50 else {
            notice = "Usa hasta 280 caracteres. Puedes guardar hasta 50 mensajes pendientes."
            return
        }
        copy.pending.append(PendingFamilyMessage(messageId: UUID().uuidString.lowercased(), circleId: circleId,
                                                senderId: senderId, text: value, createdAt: ISO8601DateFormatter().string(from: Date())))
        copy.pending[copy.pending.count - 1].recipientId = recipient.isEmpty ? nil : recipient
        guard saveCopy() else { return }
        draft = ""
        await sync()
    }

    private func sync() async {
        guard !busy, isVisible, SeismikState.shared.account?.uid == uid else { return }
        busy = true
        defer { busy = false }
        notice = nil
        for item in copy.pending {
            guard SeismikState.shared.account?.uid == uid else { return }
            guard let created = ISO8601DateFormatter().date(from: item.createdAt), Date().timeIntervalSince(created) <= 86400 else {
                notice = "Hay mensajes de más de 24 horas. Revísalos antes de volver a enviarlos."
                continue
            }
            do {
                try await SeismikAPIClient.shared.sendFamilyMessage(item)
                copy.pending.removeAll { $0.messageId == item.messageId }
                saveCopy()
            } catch {
                notice = "No se pudo enviar. El mensaje sigue guardado; reintenta con conexión."
                break
            }
        }
        do {
            let result = try await SeismikAPIClient.shared.fetchFamilyMessages(senderId: senderId, circleId: circleId, recipientId: recipient.isEmpty ? nil : recipient)
            guard SeismikState.shared.account?.uid == uid else { return }
            copy.received = result
            saveCopy()
        } catch { notice = notice ?? "Mostrando la última copia guardada. No se pudo actualizar." }
    }

    private func setBlocked(_ blocked: Bool) async {
        guard !recipient.isEmpty, !busy else { return }
        busy = true
        defer { busy = false }
        do {
            try await SeismikAPIClient.shared.blockFamilyMessages(recipientId: recipient, blocked: blocked)
            notice = blocked ? "Mensajes bloqueados para este integrante." : "Puedes intercambiar mensajes con este integrante."
        } catch { notice = "No se pudo guardar el bloqueo. Reintenta con conexión." }
    }
}

private struct FamilySMSComposer: UIViewControllerRepresentable {
    let messageBody: String
    @Environment(\.dismiss) private var dismiss
    func makeCoordinator() -> Coordinator { Coordinator { dismiss() } }
    func makeUIViewController(context: Context) -> MFMessageComposeViewController {
        let controller = MFMessageComposeViewController()
        controller.body = messageBody
        controller.messageComposeDelegate = context.coordinator
        return controller
    }
    func updateUIViewController(_ controller: MFMessageComposeViewController, context: Context) {}
    final class Coordinator: NSObject, MFMessageComposeViewControllerDelegate {
        let done: () -> Void
        init(done: @escaping () -> Void) { self.done = done }
        func messageComposeViewController(_ controller: MFMessageComposeViewController, didFinishWith result: MessageComposeResult) { done() }
    }
}

/// Preferencias de Seismik en iOS.
public struct SettingsView: View {
    @ObservedObject var state: SeismikState
    public let showsCloseButton: Bool
    @ObservedObject private var locationManager = LocationManager.shared
    @ObservedObject private var privacy = NativePrivacyModel.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined
    @State private var criticalNotificationStatus: UNNotificationSetting = .notSupported
    @State private var notificationTestMessage: String?
    @State private var showCopiedAlert = false
    @State private var browserDestination: BrowserDestination?
    @State private var showSignInProviders = false
    @State private var account: SeismikAccount? = SeismikAPIClient.shared.signedInAccount
    @State private var accountError: String?
    @State private var showPrivacyParticipation = false
    /// Con qué app se abre el epicentro; el detalle del sismo lee la misma clave.
    @AppStorage("seismik.map_provider") private var mapProviderSetting = MapProviderChoice.apple.rawValue

    public init(state: SeismikState, showsCloseButton: Bool = true) {
        self.state = state
        self.showsCloseButton = showsCloseButton
    }

    public var body: some View {
        CompatibleNavigationStack {
            Form {
                Section {
                    NavigationLink(destination: OfflineEmergencyView(state: state)) {
                        Label("Modo de emergencia sin conexión", systemImage: "bolt.shield")
                    }
                }
                // Encabezado de Identidad y Versión
                Section {
                    HStack(spacing: 14) {
                        Image("AppLogo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 52, height: 52)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                        VStack(alignment: .leading, spacing: 3) {
                            Text("Seismik")
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                                .foregroundColor(.primary)

                            Text("Versión \(versionDescription)")
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundColor(SeismikColors.systemBlue)

                            Text("Información sísmica y conexión familiar")
                                .font(.system(size: 12, weight: .regular))
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section(footer: Text(privacy.allowed
                                     ? "Puedes revisar o eliminar tus datos en myaccount.seismik.org."
                                     : "Sin activarlas solo ves los sismos públicos: no hay alertas en este iPhone, reportes ni Familia.")) {
                    Button {
                        privacy.showAccess = true
                    } label: {
                        HStack {
                            Label("Funciones personales", systemImage: privacy.allowed ? "checkmark.shield" : "lock.open")
                                .foregroundColor(.primary)
                            Spacer()
                            Text(privacy.allowed ? "Activadas" : "Apagadas").foregroundColor(.secondary)
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundColor(.secondary)
                        }
                    }
                }

                Section(header: Text("Cuenta Seismik"),
                        footer: Text("La cuenta identifica a tu familia. El envío automático de ubicación sólo funciona si lo autorizas en Familia.")) {
                    if let account {
                        HStack(spacing: 12) {
                            Image(systemName: "person.crop.circle.fill")
                                .foregroundColor(SeismikColors.systemBlue)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(account.name.isEmpty ? "Cuenta Seismik" : account.name)
                                Text(account.email).font(.caption).foregroundColor(.secondary)
                            }
                            Spacer()
                            Button("Salir", role: .destructive) {
                                Task {
                                    await state.signOutAccount()
                                    self.account = nil
                                }
                            }
                        }
                    } else {
                        Button {
                            showSignInProviders = true
                        } label: {
                            Label("Iniciar sesión", systemImage: "person.badge.key")
                        }
                    }
                }

                // Alertas críticas (Pantalla completa, simulacro, magnitudes y radio)
                Section(header: Text("Alertas críticas"),
                        footer: Text("El perímetro estima la sacudida donde estás según la magnitud, profundidad y distancia. Con sacudida fuerte (VI o más) la alarma suena siempre, sin importar tu configuración. La alerta temprana avisa desde IV y el reporte oficial desde III. Un reporte oficial de más de 30 minutos llega como aviso. El registro no sustituye los permisos del sistema y la prueba local no comprueba la entrega remota.")) {
                    HStack {
                        Text("Registro de alertas")
                        Spacer()
                        Text(state.isRegistered ? "Activo" : "Pendiente").foregroundColor(.secondary)
                    }
                    HStack {
                        Text("Conexión")
                        Spacer()
                        Text(state.connectionLabel).foregroundColor(.secondary).multilineTextAlignment(.trailing)
                    }
                    BusyButton(action: { await state.updateRegistration() }) {
                        Text("Reintentar registro de alertas")
                    }
                    Button(action: requestNotificationPermission) {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Activar alertas")
                                    .font(.body)
                                    .foregroundColor(.primary)
                                Text("Permite las alertas críticas para recibir sonido incluso con el teléfono en silencio o con un modo de concentración activo.")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Image(systemName: "arrow.up.right.square")
                                .font(.system(size: 16))
                                .foregroundColor(SeismikColors.systemBlue)
                        }
                    }

                    HStack {
                        Text("Permiso de alertas críticas")
                        Spacer()
                        Text(criticalNotificationStatus == .enabled ? "Permitido" :
                            criticalNotificationStatus == .disabled ? "Desactivado" : "No disponible")
                            .foregroundColor(.secondary)
                    }
                    Button("Abrir permisos del iPhone", action: openSystemSettings)
                    Button("Probar aviso con pantalla bloqueada en 10 s") {
                        Task { await scheduleLockedNotificationTest() }
                    }
                    if let notificationTestMessage {
                        Text(notificationTestMessage).font(.caption).foregroundColor(.secondary)
                    }

                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Probar alerta en este teléfono")
                                .font(.body)
                                .foregroundColor(.primary)
                            Text("Ejecuta una simulación local. No reporta un sismo ni avisa a otros usuarios.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Button(action: runAlertTest) {
                            Image(systemName: "play.fill")
                                .font(.system(size: 15))
                                .foregroundColor(.white)
                                .frame(width: 36, height: 36)
                                .background(Circle().fill(SeismikColors.crimson))
                        }
                        .buttonStyle(.plain)
                    }

                    Toggle(isOn: $state.receiveEarlyAlerts) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Alertas tempranas")
                                .font(.body)
                            Text("Avisos técnicos multiestación cercanos. Pueden llegar antes del reporte oficial.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .tint(SeismikColors.systemBlue)
                    .onChange(of: state.receiveEarlyAlerts) { _ in saveAlertPreferences() }

                    Toggle(isOn: $state.receiveOfficialUpdates) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Actualizaciones oficiales")
                                .font(.body)
                            Text("Magnitud, profundidad y fuente publicada por una entidad geológica.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .tint(SeismikColors.systemBlue)
                    .onChange(of: state.receiveOfficialUpdates) { _ in saveAlertPreferences() }

                    Stepper(value: $state.minimumNotificationMagnitude, in: 0...9, step: 0.5) {
                        Text(String(format: "Reportes desde M %.1f", state.minimumNotificationMagnitude))
                    }
                    .onChange(of: state.minimumNotificationMagnitude) { _ in saveAlertPreferences() }

                    // Chips interactivos de radio de cercanía (idénticos a Android)
                    ProximityRadiusChipsView(selectedRadius: $state.alertRadiusKm) {
                        saveAlertPreferences()
                    }
                }

                // Mapas y sincronización
                Section(header: Text("Mapas y sincronización"),
                        footer: Text("«Abrir epicentros con» se usa al tocar «Abrir epicentro» en un sismo. El mapa de la app es siempre Apple Maps. Si la app elegida no está instalada, se abre la versión web.")) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Abrir epicentros con")
                            .font(.body)

                        HStack {
                            Text("Abrir en:")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            Spacer()
                            Picker("Abrir epicentros con", selection: $mapProviderSetting) {
                                Text(MapProviderChoice.apple.label).tag(MapProviderChoice.apple.rawValue)
                                Text(MapProviderChoice.google.label).tag(MapProviderChoice.google.rawValue)
                            }
                            .pickerStyle(.menu)
                        }
                        .padding(.top, 4)
                    }
                    .padding(.vertical, 4)

                    Picker("Estilo de mapa en la app", selection: $state.appMapType) {
                        Text("Estándar").tag("standard")
                        Text("Satélite").tag("satellite")
                        Text("Híbrido").tag("hybrid")
                    }

                    HStack(spacing: 12) {
                        Image(systemName: "icloud")
                            .foregroundColor(.secondary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Reportes sin enviar")
                                .font(.body)
                            Text(state.pendingReportCount > 0
                                 ? "\(state.pendingReportCount) reportes pendientes de sincronizar."
                                 : "No hay reportes pendientes.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        if state.pendingReportCount > 0 {
                            Button("Reintentar") {
                                Task { await state.flushPendingReports() }
                            }
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(SeismikColors.systemBlue)
                        }
                    }
                }

                // Historial sísmico (Slider de magnitud, periodo y fuentes)
                Section(header: Text("Historial sísmico")) {
                    SliderRow(
                        title: "Magnitud mínima del historial",
                        value: $state.minMagnitude,
                        range: 0.0...7.0,
                        step: 0.5,
                        format: "%.1f",
                        prefix: "M"
                    ) {
                        refreshHistory()
                    }

                    Picker("Periodo del historial", selection: $state.historyDays) {
                        Text("24 horas").tag(1)
                        Text("7 días").tag(7)
                        Text("14 días").tag(14)
                        Text("30 días").tag(30)
                    }
                    .onChange(of: state.historyDays) { _ in refreshHistory() }

                    Toggle("Incluir detecciones preliminares", isOn: $state.includePreliminaryEvents)
                        .onChange(of: state.includePreliminaryEvents) { _ in refreshHistory() }

                    Text("Fuentes del historial")
                        .font(.system(size: 15, weight: .bold))
                        .padding(.top, 4)

                    HistorySourceRow(
                        title: "USGS · Global",
                        subtitle: "Cobertura mundial de respaldo",
                        isActive: state.isSourceActive("usgs_global")
                    ) {
                        state.toggleSource("usgs_global")
                    }

                    HistorySourceRow(
                        title: "EMSC · Europa y Mediterráneo",
                        subtitle: "Centro Sismológico Euro-Mediterráneo · fuente secundaria.",
                        isActive: state.isSourceActive("emsc_global")
                    ) {
                        state.toggleSource("emsc_global")
                    }

                    HistorySourceRow(
                        title: "Seismik / SeedLink · Preliminar",
                        subtitle: "Detección automática STA/LTA multiestación.",
                        isActive: state.isSourceActive("seismik_seedlink_preliminary")
                    ) {
                        state.toggleSource("seismik_seedlink_preliminary")
                    }

                    HistorySourceRow(
                        title: "IGP · Perú",
                        subtitle: nil,
                        isActive: state.isSourceActive("igp_peru")
                    ) {
                        state.toggleSource("igp_peru")
                    }

                    HistorySourceRow(
                        title: "INGV · Italia",
                        subtitle: nil,
                        isActive: state.isSourceActive("ingv_italy")
                    ) {
                        state.toggleSource("ingv_italy")
                    }

                    HistorySourceRow(
                        title: "GeoNet · Nueva Zelanda",
                        subtitle: nil,
                        isActive: state.isSourceActive("geonet_new_zealand")
                    ) {
                        state.toggleSource("geonet_new_zealand")
                    }

                    HistorySourceRow(
                        title: "BMKG · Indonesia",
                        subtitle: nil,
                        isActive: state.isSourceActive("bmkg_indonesia")
                    ) {
                        state.toggleSource("bmkg_indonesia")
                    }

                    HistorySourceRow(
                        title: "JMA · Japón",
                        subtitle: nil,
                        isActive: state.isSourceActive("jma_japan")
                    ) {
                        state.toggleSource("jma_japan")
                    }
                }

                // Privacidad y sensores
                Section(
                    header: Text("Privacidad y sensores"),
                    footer: Text("Los reportes necesitan una ubicación. La detección colaborativa usa el acelerómetro únicamente cuando está activada.")
                ) {
                    Toggle(isOn: Binding(get: { state.crowdsourcingEnabled }, set: { enabled in
                        if enabled { showPrivacyParticipation = true }
                        else { state.crowdsourcingEnabled = false; state.syncCrowdsourcing() }
                    })) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Detección colaborativa")
                                .font(.body)
                            Text("Activa o detiene realmente el acelerómetro de Seismik.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .tint(SeismikColors.systemBlue)
                    .disabled(!NativePrivacyAccess.permits("collaborative_detection"))
                    .alert("Participación voluntaria", isPresented: $showPrivacyParticipation) {
                        Button("Ahora no", role: .cancel) {}
                        Button("Autorizar participación") {
                            UserDefaults.standard.set(NativePrivacyAccess.version, forKey: NativePrivacyAccess.sensorVersionKey)
                            UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: "seismik.privacy.sensor_decided_at")
                            state.crowdsourcingEnabled = true
                            state.syncCrowdsourcing()
                        }
                    } message: {
                        Text(NativePrivacyAccess.disclosure + " En este iPhone, esta versión solo activa la detección mientras la app está en primer plano.")
                    }

                    Toggle(isOn: $state.preciseLocationByDefault) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Ubicación precisa en reportes")
                                .font(.body)
                            Text("Desactivada por defecto: se conserva una ubicación aproximada.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .tint(SeismikColors.systemBlue)

                    Button(action: openSystemSettings) {
                        HStack(spacing: 12) {
                            Image(systemName: "shield.lefthalf.fill")
                                .foregroundColor(SeismikColors.systemBlue)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Permisos del sistema")
                                    .font(.body)
                                    .foregroundColor(.primary)
                                Text("Ubicación, sensores y notificaciones")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Image(systemName: "arrow.up.right.square")
                                .foregroundColor(.secondary)
                        }
                    }
                }

                // Estado del dispositivo
                Section(
                    header: Text("Estado del dispositivo"),
                    footer: Text("Identificador usado para registrar las alertas y atender solicitudes de soporte. Compártelo sólo con soporte.")
                ) {
                    HStack {
                        Label("Registro de alertas", systemImage: state.isRegistered ? "checkmark.shield.fill" : "exclamationmark.shield")
                        Spacer()
                        Text(state.isRegistered ? "Activo" : "Pendiente")
                            .foregroundColor(state.isRegistered ? SeismikColors.emerald : SeismikColors.amber)
                    }

                    HStack {
                        Label("Notificaciones", systemImage: "bell.badge")
                        Spacer()
                        Text(notificationStatusLabel)
                            .foregroundColor(.secondary)
                    }

                    HStack {
                        Label("Ubicación", systemImage: "location.fill")
                        Spacer()
                        Text(locationStatusLabel)
                            .foregroundColor(.secondary)
                    }

                    if let issue = state.registrationIssue, !state.isRegistered {
                        Text(issue)
                            .font(.caption)
                            .foregroundColor(SeismikColors.amber)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Identificador de este dispositivo")
                                .font(.body)
                            Text(state.deviceId)
                                .font(.system(.caption, design: .monospaced))
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        Button {
                            UIPasteboard.general.string = state.deviceId
                            HapticManager.selection()
                            showCopiedAlert = true
                        } label: {
                            Image(systemName: "doc.on.doc")
                                .font(.system(size: 16))
                                .foregroundColor(SeismikColors.systemBlue)
                        }
                        .buttonStyle(.plain)
                    }
                }

                // Acerca de Seismik
                Section(
                    header: Text("Acerca de Seismik"),
                    footer: Text("Los cambios quedan guardados en el teléfono y se aplican inmediatamente. Seismik es independiente y no sustituye a las autoridades ni a los servicios de emergencia.")
                ) {
                    HStack {
                        Text("Versión")
                        Spacer()
                        Text(versionDescription)
                            .foregroundColor(.secondary)
                            .monospacedDigit()
                    }

                    Button("Sitio web oficial") {
                        browserDestination = BrowserDestination(url: URL(string: "https://seismik.org")!)
                    }

                    Button("Documentación y código fuente") {
                        browserDestination = BrowserDestination(url: URL(string: "https://github.com/seismik-org/seismik")!)
                    }

                    Button("Privacidad") {
                        browserDestination = BrowserDestination(url: URL(string: "https://seismik.org/terms-of-privacy")!)
                    }

                    Button("Términos del servicio") {
                        browserDestination = BrowserDestination(url: URL(string: "https://seismik.org/terms-of-service")!)
                    }
                    Button("Eliminar mi cuenta") {
                        browserDestination = BrowserDestination(url: URL(string: "https://seismik.org/delete-account/")!)
                    }
                }

                Section(header: Text("Fuentes y aviso legal")) {
                    Text("Seismik no representa ni está afiliada a ninguna entidad pública, incluido el Servicio Geológico Colombiano. No es un servicio de emergencias ni un sistema público certificado de alerta temprana. Los reportes preliminares pueden cambiar; confirma la información en la fuente original.")
                        .font(.footnote)
                    ForEach(Self.legalSources.indices, id: \.self) { index in
                        let source = Self.legalSources[index]
                        Button(source.name) {
                            browserDestination = BrowserDestination(url: URL(string: source.url)!)
                        }
                    }
                }
            }
            .navigationTitle("Configuración")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    if showsCloseButton {
                        Button("Listo") { dismiss() }
                    }
                }
            }
            .alert("Copiado", isPresented: $showCopiedAlert) {
                Button("Aceptar", role: .cancel) {}
            } message: {
                Text("Identificador del dispositivo copiado al portapapeles.")
            }
            .task {
                let permissions = await UNUserNotificationCenter.current().notificationSettings()
                notificationStatus = permissions.authorizationStatus
                criticalNotificationStatus = permissions.criticalAlertSetting
            }
            .onChange(of: scenePhase) { phase in
                if phase == .active {
                    Task {
                        let permissions = await UNUserNotificationCenter.current().notificationSettings()
                        notificationStatus = permissions.authorizationStatus
                        criticalNotificationStatus = permissions.criticalAlertSetting
                    }
                }
            }
            .sheet(item: $browserDestination) { destination in
                InAppBrowserView(url: destination.url)
                    .ignoresSafeArea()
            }
            .confirmationDialog("Iniciar sesión con", isPresented: $showSignInProviders) {
                Button("Apple") { startSignIn(provider: "apple") }
                Button("Google") { startSignIn(provider: "google") }
                Button("GitHub") { startSignIn(provider: "github") }
                Button("Correo y contraseña") { startSignIn(provider: "email") }
                Button("Cancelar", role: .cancel) {}
            }
            .alert("No se pudo iniciar sesión", isPresented: Binding(
                get: { accountError != nil },
                set: { if !$0 { accountError = nil } }
            )) {
                Button("Aceptar", role: .cancel) {}
            } message: {
                Text(accountError ?? "")
            }
        }
    }

    private var versionDescription: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "42"
        return "\(version) (\(build))"
    }

    private var notificationStatusLabel: String {
        switch notificationStatus {
        case .authorized: return "Permitidas"
        case .provisional: return "Provisionales"
        case .ephemeral: return "Temporales"
        case .denied: return "Desactivadas"
        case .notDetermined: return "Sin solicitar"
        @unknown default: return "Desconocido"
        }
    }

    private var locationStatusLabel: String {
        switch locationManager.authorizationStatus {
        case .authorizedAlways: return "Siempre"
        case .authorizedWhenInUse: return "Al usar la app"
        case .denied, .restricted: return "Desactivada"
        case .notDetermined: return "Sin solicitar"
        @unknown default: return "Desconocida"
        }
    }

    private func saveAlertPreferences() {
        Task { await state.applyAlertPreferences() }
    }

    private func refreshHistory() {
        Task { await state.refreshData() }
    }

    private func runAlertTest() {
        if showsCloseButton {
            dismiss()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                state.runAlertSimulation()
            }
        } else {
            state.runAlertSimulation()
        }
    }

    private func requestNotificationPermission() {
        Task {
            notificationStatus = await state.requestNotificationPermission()
            criticalNotificationStatus = await UNUserNotificationCenter.current()
                .notificationSettings().criticalAlertSetting
            if notificationStatus == .denied,
               let url = URL(string: UIApplication.openSettingsURLString) {
                _ = await UIApplication.shared.open(url)
            }
        }
    }

    private func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        Task { _ = await UIApplication.shared.open(url) }
    }

    private func scheduleLockedNotificationTest() async {
        let center = UNUserNotificationCenter.current()
        let permissions = await center.notificationSettings()
        guard permissions.authorizationStatus == .authorized else {
            notificationTestMessage = "Activa primero las notificaciones del iPhone."
            return
        }
        let content = UNMutableNotificationContent()
        content.title = "PRUEBA LOCAL · Seismik"
        content.body = "No es un sismo real. Esta prueba no avisa a tu familia."
        if permissions.criticalAlertSetting == .enabled {
            content.sound = .defaultCritical
            content.interruptionLevel = .critical
        } else {
            content.sound = .default
        }
        do {
            try await center.add(UNNotificationRequest(identifier: "seismik-local-locked-test",
                content: content, trigger: UNTimeIntervalNotificationTrigger(timeInterval: 10, repeats: false)))
            notificationTestMessage = permissions.criticalAlertSetting == .enabled
                ? "Bloquea el iPhone: aviso crítico local en 10 segundos."
                : "Prueba normal en 10 segundos; Critical Alerts aún no está permitido."
        } catch { notificationTestMessage = "No se pudo programar la prueba local." }
    }

    private static let legalSources: [(name: String, url: String)] = [
        ("Servicio Geológico Colombiano (SGC)", "https://sismo.sgc.gov.co/"),
        ("Comunicado oficial de Seismik sobre el SGC", "https://seismik.org/comunicado-sgc/"),
        ("USGS", "https://www.usgs.gov/programs/earthquake-hazards"),
        ("Instituto Geofísico del Perú", "https://censis.igp.gob.pe/"),
        ("INGV · Italia", "https://terremoti.ingv.it/"),
        ("GeoNet · Nueva Zelanda", "https://www.geonet.org.nz/earthquake"),
        ("BMKG · Indonesia", "https://www.bmkg.go.id/gempabumi"),
        ("JMA · Japón", "https://www.data.jma.go.jp/multi/quake/index.html?lang=en"),
        ("EMSC/CSEM", "https://www.emsc-csem.org/")
    ]

    private func startSignIn(provider: String) {
        SeismikOAuthSignIn.shared.start(provider: provider) { result in
            DispatchQueue.main.async {
                switch result {
                case let .success(identity):
                    self.account = identity
                    Task { await state.accountDidSignIn(identity) }
                case let .failure(error): self.accountError = error.localizedDescription
                }
            }
        }
    }
}

// MARK: - Componentes Auxiliares de Configuración

private struct SliderRow: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let format: String
    let prefix: String
    let onChange: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .font(.body)
                Spacer()
                Text("\(prefix) \(String(format: format, value))")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(SeismikColors.systemBlue)
            }

            Slider(value: $value, in: range, step: step) {
                Text(title)
            } onEditingChanged: { ended in
                if ended {
                    HapticManager.selection()
                    onChange()
                }
            }
            .tint(SeismikColors.systemBlue)
        }
        .padding(.vertical, 4)
    }
}

private struct ProximityRadiusChipsView: View {
    @Binding var selectedRadius: Double
    let onChange: () -> Void

    let radii: [Double] = [50, 100, 150, 250, 400, 600]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Radio para detecciones sin magnitud")
                .font(.body)
            Text("Una detección preliminar sin magnitud todavía no tiene perímetro: se usa este radio de respaldo. También se conserva la configuración anterior cuando falta el epicentro.")
                .font(.caption).foregroundColor(.secondary)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 85), spacing: 8)], spacing: 8) {
                ForEach(radii, id: \.self) { r in
                    let isSelected = Int(selectedRadius) == Int(r)
                    Button {
                        selectedRadius = r
                        HapticManager.selection()
                        onChange()
                    } label: {
                        HStack(spacing: 4) {
                            if isSelected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11, weight: .bold))
                            }
                            Text("\(Int(r)) km")
                                .font(.system(size: 13, weight: isSelected ? .bold : .medium))
                        }
                        .foregroundColor(isSelected ? .white : .primary)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 12)
                        .frame(maxWidth: .infinity)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(isSelected ? SeismikColors.systemBlue : Color.secondary.opacity(0.12))
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

private struct HistorySourceRow: View {
    let title: String
    let subtitle: String?
    let isActive: Bool
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: isActive ? "checkmark.square.fill" : "square")
                    .foregroundColor(isActive ? SeismikColors.systemBlue : .secondary)
                    .font(.system(size: 18))
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.body)
                        .foregroundColor(.primary)
                    if let subtitle = subtitle {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                Spacer()
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Búsqueda de familiares (iPhone nativo)

/// Tras un sismo cada integrante avisa si está bien o necesita ayuda. Ese toque
/// comparte su ubicación con el círculo durante unas horas y avisa a los demás.
/// La cuenta identifica a cada persona; nada se comparte sin tocar un botón.
public struct FamilySafetyView: View {
    public let showsCloseButton: Bool
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var locationManager = LocationManager.shared
    @ObservedObject private var appState = SeismikState.shared

    @State private var circle: FamilyCircle?
    @State private var usingSavedCircle = false
    @State private var nicknames: [String: String] = [:]
    @State private var editingMember: FamilyMember?
    @State private var nicknameText = ""
    @State private var nicknameScope: (uid: String, circle: String)?
    @State private var isLoading = false
    @State private var isReporting = false
    @State private var reportingHelp = false
    @State private var checkedUID: String?
    @State private var loadFailed = false
    @State private var signingProvider: String?
    @State private var savingAutoLocation = false
    @State private var showRename = false
    @State private var newCircleName = ""
    @State private var displayName = ""
    @State private var circleName = "Mi familia"
    @State private var inviteCode = ""
    @State private var precise = false
    @State private var message: String?
    @State private var region = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 4.65, longitude: -74.05),
        span: MKCoordinateSpan(latitudeDelta: 4.0, longitudeDelta: 4.0)
    )
    public init(showsCloseButton: Bool = true) {
        self.showsCloseButton = showsCloseButton
    }

    public var body: some View {
        CompatibleNavigationStack {
            Group {
                if appState.account == nil {
                    signInContent
                } else if let circle {
                    circleContent(circle)
                } else if loadFailed && !isLoading {
                    VStack(spacing: 16) {
                        Text("No pudimos verificar tu círculo.")
                        BusyButton(action: { await reload() }) { Text("Volver a consultar") }
                            .buttonStyle(.borderedProminent)
                    }
                    .padding(24)
                } else if isLoading || checkedUID != appState.account?.uid {
                    ProgressView("Verificando tu círculo…")
                } else {
                    enrollmentContent
                }
            }
            .navigationTitle("Familia")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    if showsCloseButton {
                        Button("Listo") { dismiss() }
                    }
                }
            }
            .task(id: appState.account?.uid) { await reload(); await appState.checkAgeSignal() }
            .sheet(isPresented: $showRename) {
                CompatibleNavigationStack {
                    Form {
                        TextField("Nombre de la familia", text: $newCircleName)
                            .onChange(of: newCircleName) { value in newCircleName = String(value.prefix(48)) }
                        BusyButton(action: { await renameCircle() }) { Text("Guardar") }
                            .disabled(trimmed(newCircleName).isEmpty)
                    }
                    .navigationTitle("Nombre de la familia")
                    .toolbar {
                        ToolbarItem(placement: .navigationBarLeading) { Button("Cancelar") { showRename = false } }
                    }
                }
            }
            .sheet(item: $editingMember) { member in
                CompatibleNavigationStack {
                    Form {
                        Section(footer: Text("Sólo cambia en este iPhone. Deja vacío para usar el nombre original.")) {
                            TextField(member.displayName, text: $nicknameText)
                                .onChange(of: nicknameText) { value in nicknameText = String(value.prefix(40)) }
                        }
                    }
                    .navigationTitle("Sobrenombre privado")
                    .toolbar {
                        ToolbarItem(placement: .navigationBarLeading) { Button("Cancelar") { editingMember = nil } }
                        ToolbarItem(placement: .navigationBarTrailing) {
                            Button("Guardar") {
                                guard let scope = nicknameScope, appState.account?.uid == scope.uid,
                                      circle?.circleId == scope.circle else { editingMember = nil; return }
                                let name = nicknameText.trimmingCharacters(in: .whitespacesAndNewlines)
                                if name.isEmpty { nicknames.removeValue(forKey: member.id) }
                                else { nicknames[member.id] = name }
                                FamilyNicknameStoreNative.save(nicknames, uid: scope.uid, circle: scope.circle)
                                editingMember = nil
                            }
                        }
                    }
                }
            }
            .onChange(of: appState.familyUpdates) { _ in
                Task { await reload() }
            }
            .alert("Familia", isPresented: Binding(
                get: { message != nil }, set: { if !$0 { message = nil } }
            )) {
                Button("Aceptar", role: .cancel) {}
            } message: {
                Text(message ?? "")
            }
        }
    }

    private var signInContent: some View {
        ScrollView {
            VStack(spacing: 18) {
                Image(systemName: "person.2.wave.2.fill")
                    .font(.system(size: 44, weight: .medium))
                    .foregroundColor(SeismikColors.systemBlue)
                    .padding(.top, 24)
                Text("Avísale a tu familia que estás bien")
                    .font(.title2.weight(.bold))
                    .multilineTextAlignment(.center)
                Text("Tras un sismo, cada integrante de tu círculo reporta si está bien o necesita ayuda. Ese reporte comparte su ubicación con la familia durante unas horas y les llega como notificación.")
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                Text("Necesitas iniciar sesión. Compartir ubicación requiere tu permiso: un reporte manual o activar la opción automática.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                if signingProvider != nil {
                    ProgressView("Iniciando sesión…")
                }
                // Apple exige que su botón sea al menos tan visible como los demás.
                Button {
                    signIn(provider: "apple")
                } label: {
                    Label("Iniciar sesión con Apple", systemImage: "apple.logo")
                        .font(.body.weight(.semibold))
                        .foregroundColor(Color(UIColor.systemBackground))
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(Color.primary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                .padding(.top, 8)
                Button {
                    signIn(provider: "google")
                } label: {
                    Label("Iniciar sesión con Google", systemImage: "person.badge.key.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                Button("Iniciar sesión con GitHub") { signIn(provider: "github") }
                    .font(.footnote)
                Button {
                    signIn(provider: "email")
                } label: {
                    Label("Entrar o registrarme con correo", systemImage: "envelope")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
            .disabled(signingProvider != nil)
            .padding(24)
        }
    }

    private var enrollmentContent: some View {
        Form {
            Section {
                Label("Hola, \(firstName)", systemImage: "hand.wave.fill")
                    .foregroundColor(SeismikColors.systemBlue)
                Text("Crea el círculo de tu familia o únete con el código que te envió quien lo creó. Cada código sirve una sola vez y vence en 24 horas.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                if let notice = appState.ageNotice {
                    Text(notice)
                        .font(.footnote)
                }
            }
            Section("Crear círculo") {
                TextField("Cómo te verá tu familia", text: $displayName)
                TextField("Nombre del círculo", text: $circleName)
                BusyButton(action: { await createCircle() }) { Text("Crear círculo") }
                    .disabled(trimmed(displayName).isEmpty)
            }
            Section("Unirse con invitación") {
                TextField("Código de invitación", text: $inviteCode)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                TextField("Cómo te verá tu familia", text: $displayName)
                BusyButton(action: { await joinCircle() }) { Text("Unirme al círculo") }
                    .disabled(trimmed(inviteCode).isEmpty || trimmed(displayName).isEmpty)
            }
            Section {
                BusyButton(role: .destructive, action: { await appState.signOutAccount() }) {
                    Text("Cerrar sesión")
                }
            }
        }
        .onAppear {
            if displayName.isEmpty { displayName = firstName }
        }
    }

    private func circleContent(_ circle: FamilyCircle) -> some View {
        Form {
            if usingSavedCircle {
                Section { Text("Sin actualizar: lista guardada de tu familia. Las ubicaciones y estados se consultan de nuevo cuando vuelve la conexión.").font(.caption).foregroundColor(.secondary) }
            }
            Section(footer: Text("Comparte durante una hora la última ubicación registrada hace menos de una hora, redondeada. No es GPS en vivo y no confirma que estés bien. Puedes revocarlo aquí o al dejar de compartir.")) {
                if savingAutoLocation {
                    ProgressView("Guardando…")
                }
                Toggle("Ubicación automática tras una alerta", isOn: Binding(
                    get: { circle.automaticLocationSharing ?? false },
                    set: { enabled in
                        Task {
                            savingAutoLocation = true
                            defer { savingAutoLocation = false }
                            do {
                                try await SeismikAPIClient.shared.setAutomaticFamilyLocation(enabled)
                                await reload()
                            } catch { message = "No se pudo guardar. La opción no cambió." }
                        }
                    }
                ))
            }
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    Text(appState.pendingFamilyCheckIn == nil ? "¿Estás bien?" : "Tras el sismo, ¿estás bien?")
                        .font(.title3.weight(.bold))
                    if let event = appState.pendingFamilyCheckIn {
                        Text(eventLabel(event))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    if let last = circle.members.first(where: { $0.isYou })?.status {
                        Text("Tu último aviso: \(last.needsHelp ? "necesitas ayuda" : "estás bien") · \(ago(last.reportedAt))")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    HStack(spacing: 10) {
                        Button {
                            Task { await report(needsHelp: false) }
                        } label: {
                            HStack {
                                if isReporting && !reportingHelp { ProgressView() }
                                Label("Estoy bien", systemImage: "checkmark.circle.fill")
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.green)

                        Button {
                            Task { await report(needsHelp: true) }
                        } label: {
                            HStack {
                                if isReporting && reportingHelp { ProgressView() }
                                Label("Necesito ayuda", systemImage: "exclamationmark.triangle.fill")
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.red)
                    }
                    .controlSize(.large)
                    .disabled(isReporting)
                    Toggle("Compartir ubicación precisa", isOn: $precise)
                    Text("Tu ubicación se comparte con tu familia durante 4 horas y luego se borra. Sin la precisa ven una zona aproximada.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.vertical, 4)
            }

            if let uid = appState.account?.uid, let member = circle.members.first(where: { $0.isYou }), let senderId = member.memberId {
                Section("Mensajes de tu familia") {
                    FamilyMessagesNativeView(uid: uid, circleId: circle.circleId, senderId: senderId, members: circle.members)
                        .id(uid + circle.circleId)
                }
            }

            let located = circle.members.filter { $0.location != nil }
            if !located.isEmpty {
                Section("Mapa de tu familia") {
                    Map(coordinateRegion: $region, annotationItems: located) { member in
                        MapMarker(
                            coordinate: CLLocationCoordinate2D(
                                latitude: member.location!.latitude,
                                longitude: member.location!.longitude
                            ),
                            tint: member.status == nil ? .blue : statusColor(member.status)
                        )
                    }
                    .frame(height: 240)
                    .environment(\.colorScheme, .light)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }

            Section("Integrantes de \(circle.circleName)") {
                if circle.isOwner == true {
                    Button {
                        newCircleName = circle.circleName
                        showRename = true
                    } label: {
                        Label("Cambiar el nombre de la familia", systemImage: "pencil")
                    }
                }
                ForEach(circle.members) { member in
                    HStack(spacing: 12) {
                        Image(systemName: statusSymbol(member.status))
                            .font(.title3)
                            .foregroundColor(statusColor(member.status))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(member.isYou ? "\(nicknames[member.id] ?? member.displayName) · Tú" : (nicknames[member.id] ?? member.displayName))
                            if nicknames[member.id] != nil { Text(member.displayName).font(.caption).foregroundColor(.secondary) }
                            Text(statusLabel(member.status))
                                .font(.caption)
                                .foregroundColor(.secondary)
                            if let note = member.status?.message {
                                Text("«\(note)»")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Text(locationLabel(member.location))
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Button {
                            nicknameText = nicknames[member.id] ?? ""
                            editingMember = member
                        } label: { Image(systemName: "pencil") }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Editar sobrenombre de \(member.displayName)")
                    }
                }
                if circle.isOwner == true {
                    BusyButton(action: { await createInvitation() }) { Text("Crear y copiar invitación") }
                }
            }

            Section(footer: Text("Seismik no sustituye a los servicios de emergencia. Si alguien está en peligro, llama a la línea de emergencias de tu país.")) {
                BusyButton(role: .destructive, action: { await stopSharing() }) {
                    Text("Dejar de compartir mi ubicación")
                }
                BusyButton(role: .destructive, action: {
                    await appState.signOutAccount()
                    self.circle = nil
                }) {
                    Text("Cerrar sesión")
                }
            }
        }
    }

    private var firstName: String {
        let name = appState.account?.name.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if let first = name.split(separator: " ").first { return String(first) }
        return appState.account?.email.components(separatedBy: "@").first ?? ""
    }

    private func trimmed(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func statusSymbol(_ status: FamilyStatus?) -> String {
        guard let status else { return "questionmark.circle" }
        return status.needsHelp ? "exclamationmark.triangle.fill" : "checkmark.circle.fill"
    }

    private func statusColor(_ status: FamilyStatus?) -> Color {
        guard let status else { return .secondary }
        return status.needsHelp ? .red : .green
    }

    private func statusLabel(_ status: FamilyStatus?) -> String {
        guard let status else { return "Sin aviso reciente" }
        return "\(status.needsHelp ? "Necesita ayuda" : "Está bien") · \(ago(status.reportedAt))"
    }

    private func locationLabel(_ location: FamilyLocation?) -> String {
        guard let location else { return "No comparte ubicación" }
        if location.source == "automatic_alert" { return "Última ubicación registrada · no es GPS en vivo" }
        return location.precision == "precise" ? "Ubicación precisa" : "Ubicación aproximada"
    }

    private func ago(_ iso: String?) -> String {
        guard let iso else { return "hace un momento" }
        // El servidor envía microsegundos, que ISO8601DateFormatter no admite.
        let normalized = iso.replacingOccurrences(of: "\\.[0-9]+", with: "", options: .regularExpression)
        guard let date = ISO8601DateFormatter().date(from: normalized) else { return "hace un momento" }
        let minutes = Int(Date().timeIntervalSince(date) / 60)
        if minutes < 1 { return "hace un momento" }
        if minutes < 60 { return "hace \(minutes) min" }
        if minutes < 1_440 { return "hace \(minutes / 60) h" }
        return "hace \(minutes / 1_440) d"
    }

    private func eventLabel(_ event: SeismicEvent) -> String {
        let magnitude = event.magnitude.map { String(format: "M %.1f", $0) } ?? "Sismo"
        guard let place = event.displayPlace else { return magnitude }
        return "\(magnitude) · \(place)"
    }

    private func signIn(provider: String) {
        signingProvider = provider
        SeismikOAuthSignIn.shared.start(provider: provider) { result in
            DispatchQueue.main.async {
                signingProvider = nil
                switch result {
                case let .success(identity):
                    Task { await appState.accountDidSignIn(identity) }
                case let .failure(error):
                    // Cerrar la hoja de inicio de sesión no es un error que mostrar.
                    if let authError = error as? ASWebAuthenticationSessionError,
                       authError.code == .canceledLogin {
                        return
                    }
                    message = "No se pudo iniciar sesión. Revisa tu conexión e inténtalo de nuevo."
                }
            }
        }
    }

    private func reload() async {
        guard let uid = appState.account?.uid else {
            circle = nil
            nicknames = [:]
            nicknameScope = nil
            editingMember = nil
            return
        }
        isLoading = true
        loadFailed = false
        defer { isLoading = false }
        do {
            let loaded = try await SeismikAPIClient.shared.fetchFamilyCircle()
            guard appState.account?.uid == uid else { return }
            circle = loaded
            checkedUID = uid
            usingSavedCircle = false
            saveCircleMembership(loaded, uid: uid)
            nicknameScope = loaded.map { (uid: uid, circle: $0.circleId) }
            nicknames = loaded.map { FamilyNicknameStoreNative.load(uid: uid, circle: $0.circleId) } ?? [:]
            if let first = circle?.members.first(where: { $0.location != nil })?.location {
                region.center = CLLocationCoordinate2D(latitude: first.latitude, longitude: first.longitude)
            }
        } catch SeismikAPIError.accountRequired {
            appState.accountSessionExpired()
        } catch let error as SeismikAPIError where error.isDeviceSessionRejected {
            // Do not discard the circle or account during device-token rotation.
            message = nil
            loadFailed = true
            await appState.updateRegistration()
        } catch let error as SeismikAPIError where error.isAccountSessionRejected {
            appState.accountSessionExpired()
            message = "Tu sesión venció. Inicia sesión de nuevo para ver a tu familia."
        } catch {
            guard appState.account?.uid == uid else { return }
            if circle == nil {
                circle = savedCircleMembership(uid: uid)
                usingSavedCircle = circle != nil
                loadFailed = circle == nil
            }
            message = usingSavedCircle ? "Mostrando la lista guardada de tu familia. Puedes preparar mensajes pendientes o usar SMS." : "No se pudo cargar tu familia ahora. Revisa tu conexión e inténtalo de nuevo."
        }
    }

    private func circleCacheKey(_ uid: String) -> String {
        "family.circle." + SHA256.hash(data: Data(uid.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    private func saveCircleMembership(_ circle: FamilyCircle?, uid: String) {
        do {
            guard let circle else { try KeychainStore.shared.remove(circleCacheKey(uid)); return }
            let data = try JSONEncoder().encode(circle)
            var object = try JSONSerialization.jsonObject(with: data) as! [String: Any]
            object["members"] = (object["members"] as? [[String: Any]] ?? []).map { member in
                var stripped = member
                stripped.removeValue(forKey: "location")
                stripped.removeValue(forKey: "status")
                return stripped
            }
            let membership = try JSONSerialization.data(withJSONObject: object)
            try KeychainStore.shared.set(membership.base64EncodedString(), for: circleCacheKey(uid))
        } catch { /* A local cache failure never blocks the online family. */ }
    }

    private func savedCircleMembership(uid: String) -> FamilyCircle? {
        guard let raw = try? KeychainStore.shared.string(for: circleCacheKey(uid)),
              let data = Data(base64Encoded: raw) else { return nil }
        return try? JSONDecoder().decode(FamilyCircle.self, from: data)
    }

    private func report(needsHelp: Bool) async {
        reportingHelp = needsHelp
        isReporting = true
        defer { isReporting = false }
        locationManager.requestPermission()
        let coordinate = locationManager.currentCoordinate
        do {
            try await SeismikAPIClient.shared.reportFamilyStatus(
                needsHelp: needsHelp,
                eventId: appState.pendingFamilyCheckIn?.id,
                latitude: coordinate?.latitude,
                longitude: coordinate?.longitude,
                precise: precise
            )
            appState.pendingFamilyCheckIn = nil
            if coordinate == nil {
                message = "Aviso enviado sin ubicación. Permite la ubicación para compartirla con tu familia."
            } else {
                message = "Seismik recibió tu aviso. Esto no confirma que tu familia lo haya leído."
            }
            await reload()
        } catch let error as SeismikAPIError where error.isDeviceSessionRejected {
            // Keep the pending check-in so the person can retry after registration.
            message = nil
            await appState.updateRegistration()
        } catch let error as SeismikAPIError where error.isAccountSessionRejected {
            appState.accountSessionExpired()
            message = "Tu sesión venció. Inicia sesión de nuevo para avisar a tu familia."
        } catch {
            message = "No se pudo enviar el aviso. Revisa tu conexión e inténtalo otra vez."
        }
    }

    private func renameCircle() async {
        do {
            try await SeismikAPIClient.shared.renameFamilyCircle(newCircleName)
            showRename = false
            await reload()
        } catch let error as SeismikAPIError where error.isAccountSessionRejected {
            showRename = false
            appState.accountSessionExpired()
        } catch let error as SeismikAPIError where error.isDeviceSessionRejected {
            showRename = false
            message = nil
            await appState.updateRegistration()
        } catch {
            showRename = false
            message = "No se pudo cambiar el nombre. Inténtalo otra vez."
        }
    }

    private func createCircle() async {
        do {
            try await SeismikAPIClient.shared.createFamilyCircle(displayName: displayName, circleName: circleName)
            await reload()
        } catch let error as SeismikAPIError where error.isAccountSessionRejected {
            appState.accountSessionExpired()
        } catch let error as SeismikAPIError where error.isDeviceSessionRejected {
            message = nil
            await appState.updateRegistration()
        } catch { message = "No se pudo crear el círculo. Inténtalo otra vez." }
    }

    private func joinCircle() async {
        do {
            try await SeismikAPIClient.shared.joinFamilyCircle(inviteCode: inviteCode, displayName: displayName)
            await reload()
        } catch let error as SeismikAPIError where error.isAccountSessionRejected {
            appState.accountSessionExpired()
        } catch let error as SeismikAPIError where error.isDeviceSessionRejected {
            message = nil
            await appState.updateRegistration()
        } catch { message = "El código no es válido, ya venció o tu cuenta ya está en un círculo." }
    }

    private func createInvitation() async {
        do {
            let code = try await SeismikAPIClient.shared.createFamilyInvitation(displayName: "Familiar")
            UIPasteboard.general.string = code
            message = "Invitación copiada. Vence en 24 horas y sirve una sola vez."
        } catch let error as SeismikAPIError where error.isAccountSessionRejected {
            appState.accountSessionExpired()
        } catch let error as SeismikAPIError where error.isDeviceSessionRejected {
            message = nil
            await appState.updateRegistration()
        } catch { message = "Sólo quien creó el círculo puede invitar." }
    }

    private func stopSharing() async {
        do {
            try await SeismikAPIClient.shared.stopSharingFamilyLocation()
            await reload()
        } catch let error as SeismikAPIError where error.isAccountSessionRejected {
            appState.accountSessionExpired()
        } catch let error as SeismikAPIError where error.isDeviceSessionRejected {
            message = nil
            await appState.updateRegistration()
        } catch { message = "No se pudo borrar tu ubicación. Revisa tu conexión." }
    }
}


/// Local emergency kit: no authentication or network calls to open this screen.
/// Guía de emergencia que funciona sin red ni sesión. Se enciende sola cuando el teléfono pierde la señal y se
/// apaga sola cuando vuelve; también se puede abrir desde Configuración y dejar fija.
struct OfflineEmergencyView: View {
    @ObservedObject var state: SeismikState
    var showsCloseButton = false
    @Environment(\.dismiss) private var dismiss
    @AppStorage("seismik.emergency.meeting_notes") private var notes = ""
    @State private var cached: [SeismicEvent] = []
    @State private var cacheDate: Date?
    @State private var showReport = false
    @State private var syncing = false
    @State private var syncMessage: String?

    private static let notesLimit = 1000

    var body: some View {
        CompatibleNavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    statusCard
                    shakingCard
                    afterCard
                    meetingCard
                    reportsCard
                    savedQuakesCard
                    optionsCard
                    footer
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Modo de emergencia")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    if showsCloseButton {
                        Button("Listo") { dismiss() }
                    }
                }
            }
            .sheet(isPresented: $showReport) { FeltReportView(preselectedEvent: nil) }
            .onAppear(perform: reloadCache)
        }
    }

    // MARK: - Tarjetas

    private var statusCard: some View {
        let active = state.offlineEmergencyMode
        let tint: Color = state.hasSignal ? (active ? SeismikColors.amber : SeismikColors.emerald) : SeismikColors.crimson
        return card(
            title: state.hasSignal ? (active ? "Modo de emergencia fijado" : "Hay señal") : "Sin señal",
            systemImage: state.hasSignal ? (active ? "bolt.shield.fill" : "antenna.radiowaves.left.and.right") : "wifi.slash",
            tint: tint
        ) {
            Text(statusText)
                .font(.subheadline)
            Text("Sin red no llegan sismos nuevos ni se actualiza la ubicación de tu familia. Lo guardado en el teléfono no confirma que alguien esté a salvo.")
                .font(.footnote)
                .foregroundColor(.secondary)
            Button {
                Task { await retry() }
            } label: {
                HStack {
                    if syncing { ProgressView().padding(.trailing, 4) }
                    Text(syncing ? "Buscando señal…" : "Buscar señal y sincronizar")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(SeismikColors.systemBlue)
                .foregroundColor(.white)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .disabled(syncing)
            if let syncMessage {
                Text(syncMessage).font(.footnote).foregroundColor(.secondary)
            }
        }
    }

    private var statusText: String {
        if !state.hasSignal {
            return "El modo de emergencia está activo. Usa la guía y tus notas de abajo. Los reportes quedan en cola y salen solos cuando vuelva la señal."
        }
        if state.offlineEmergencyMode {
            return "Seguirá activo aunque haya señal, porque lo fijaste. Puedes apagarlo al final de esta pantalla."
        }
        return "Se activa solo si pierdes la señal y se apaga solo cuando vuelve."
    }

    private var shakingCard: some View {
        card(title: "Si está temblando", systemImage: "exclamationmark.triangle.fill", tint: SeismikColors.crimson) {
            step(1, "Agáchate", "Ponte de rodillas y protege tu cabeza y tu cuello.")
            step(2, "Cúbrete", "Métete bajo una mesa sólida o pégate a un muro interior.")
            step(3, "Sujétate", "Quédate así hasta que pare la sacudida.")
            Text("Aléjate de ventanas y de objetos que puedan caer. No uses ascensores.")
                .font(.footnote)
                .foregroundColor(.secondary)
        }
    }

    private var afterCard: some View {
        card(title: "Cuando pare", systemImage: "checkmark.shield.fill", tint: SeismikColors.emerald) {
            bullet("Revisa si hay personas heridas y pide ayuda: en Colombia, llama al 123.")
            bullet("Prepárate para réplicas: vuelve a agacharte, cubrirte y sujetarte.")
            bullet("Si hueles gas o ves daños, sal con cuidado y aléjate del edificio.")
            bullet("Escribe mensajes de texto y deja las llamadas libres para las emergencias.")
        }
    }

    private var meetingCard: some View {
        card(title: "Punto de encuentro y notas", systemImage: "mappin.and.ellipse", tint: SeismikColors.systemBlue) {
            ZStack(alignment: .topLeading) {
                TextEditor(text: $notes)
                    .frame(minHeight: 110)
                    .padding(6)
                    .background(Color(.tertiarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .onChange(of: notes) { value in
                        if value.count > Self.notesLimit { notes = String(value.prefix(Self.notesLimit)) }
                    }
                if notes.isEmpty {
                    Text("Dónde se reúne tu familia, teléfonos, medicinas…")
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 14)
                        .allowsHitTesting(false)
                }
            }
            HStack {
                Text("Se guardan sólo en este teléfono; no se envían a Seismik ni a tu familia.")
                Spacer(minLength: 8)
                Text("\(notes.count)/\(Self.notesLimit)")
            }
            .font(.caption)
            .foregroundColor(.secondary)
        }
    }

    private var reportsCard: some View {
        card(title: "Reportes", systemImage: "square.and.pencil", tint: SeismikColors.amber) {
            Text(pendingText)
                .font(.subheadline)
            Button {
                showReport = true
            } label: {
                Label("Preparar un reporte «Lo sentí»", systemImage: "waveform.path.ecg")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Text("Sin señal queda guardado en el teléfono y no se entrega hasta que vuelva.")
                .font(.footnote)
                .foregroundColor(.secondary)
        }
    }

    private var pendingText: String {
        switch state.pendingReportCount {
        case 0: return "No tienes reportes pendientes."
        case 1: return "1 reporte pendiente. Aún no se ha entregado."
        default: return "\(state.pendingReportCount) reportes pendientes. Aún no se han entregado."
        }
    }

    private var savedQuakesCard: some View {
        card(title: "Últimos sismos guardados", systemImage: "clock.arrow.circlepath", tint: SeismikColors.glacier) {
            if let date = cacheDate {
                Text("Copia del \(date.formatted(date: .abbreviated, time: .shortened)). No son datos en vivo.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
            if cached.isEmpty {
                Text("Todavía no hay sismos guardados. La guía y las notas funcionan igual sin red.")
                    .font(.subheadline)
            }
            ForEach(Array(cached.prefix(8))) { event in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(event.magnitude.map { String(format: "M %.1f", $0) } ?? "M —")
                        .font(.subheadline.weight(.semibold))
                        .frame(width: 58, alignment: .leading)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(event.displayPlace ?? "Epicentro en revisión")
                            .font(.subheadline)
                        Text(event.detectedAt?.formatted(date: .abbreviated, time: .shortened) ?? "Fecha no disponible")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }

    private var optionsCard: some View {
        card(title: "Opciones", systemImage: "slider.horizontal.3", tint: .secondary) {
            Toggle("Mantener activo aunque haya señal", isOn: Binding(
                get: { state.emergencyPinned },
                set: { state.setEmergencyPinned($0) }
            ))
            Text("Útil si la señal es tan débil que nada carga. No apaga las alertas: seguirás recibiéndolas cuando haya red.")
                .font(.footnote)
                .foregroundColor(.secondary)
        }
    }

    private var footer: some View {
        VStack(spacing: 6) {
            Text("Guía basada en las recomendaciones de los CDC. Seismik es independiente y no representa a ninguna entidad pública.")
            if let url = URL(string: "https://www.cdc.gov/earthquakes/safety/index.html") {
                Link("Fuente de la guía (necesita conexión)", destination: url)
            }
        }
        .font(.caption)
        .foregroundColor(.secondary)
        .multilineTextAlignment(.center)
        .padding(.horizontal, 8)
        .padding(.bottom, 12)
    }

    // MARK: - Piezas

    private func card<Content: View>(
        title: String,
        systemImage: String,
        tint: Color,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: systemImage)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(tint)
                    .frame(width: 26)
                Text(title).font(.headline)
            }
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func step(_ number: Int, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.headline)
                .foregroundColor(.white)
                .frame(width: 28, height: 28)
                .background(SeismikColors.crimson)
                .clipShape(Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.title3.weight(.bold))
                Text(detail).font(.subheadline).foregroundColor(.secondary)
            }
        }
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("•").font(.subheadline.weight(.bold))
            Text(text).font(.subheadline)
        }
    }

    // MARK: - Acciones

    private func reloadCache() {
        cached = SeismikAPIClient.shared.cachedEvents()
        cacheDate = SeismikAPIClient.shared.cachedEventsDate
    }

    private func retry() async {
        syncing = true
        syncMessage = nil
        let connected = await state.retryConnection()
        reloadCache()
        syncMessage = connected
            ? "Sincronizado con la señal disponible."
            : "Sigue sin haber señal. Lo intentamos solos en cuanto vuelva."
        syncing = false
    }
}
