import Combine
import CoreLocation
import CryptoKit
#if canImport(DeclaredAgeRange)
import DeclaredAgeRange
#endif
import Foundation
import Network
import SwiftUI
import UserNotifications
import UIKit

/// Cuándo está activo el modo de emergencia: solo, sin señal; apagado, con señal. La persona puede dejarlo fijo
/// (por ejemplo con una señal tan débil que nada carga) y entonces sólo ella lo apaga.
enum EmergencyModePolicy {
    static func isActive(hasSignal: Bool, pinned: Bool) -> Bool { !hasSignal || pinned }
}

/// Avisa cuando el teléfono pierde o recupera la red. Un corte de unos segundos (un túnel, un cambio de antena) no
/// activa el modo, y una red que acaba de volver espera un instante a estabilizarse antes de apagarlo.
@MainActor
final class ConnectivityMonitor {
    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "org.seismik.connectivity")
    private var pending: Task<Void, Never>?
    private var last: Bool?
    var onChange: (@MainActor (Bool) -> Void)?

    func start() {
        monitor.pathUpdateHandler = { [weak self] path in
            let reachable = path.status == .satisfied
            Task { @MainActor in self?.consider(reachable) }
        }
        monitor.start(queue: queue)
    }

    private func consider(_ reachable: Bool) {
        pending?.cancel()
        let delay: UInt64 = reachable ? 1_500_000_000 : 4_000_000_000
        pending = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: delay)
            guard !Task.isCancelled, let self, self.last != reachable else { return }
            self.last = reachable
            self.onChange?(reachable)
        }
    }
}

/// Estado global reactivo para la aplicación Seismik en iOS.
@MainActor
public final class SeismikState: ObservableObject {
    public static let shared = SeismikState()

    /// Arranca vacío a propósito: mostrar sismos de ejemplo con el sello de
    /// una agencia oficial sería peor que no mostrar nada.
    @Published public var events: [SeismicEvent] = []
    @Published public var stations: [SeismicStation] = []
    @Published public var selectedEvent: SeismicEvent?
    @Published public private(set) var activeAlert: SeismicEvent?
    private var alertDeadline: Date?
    private var alertCloseTask: Task<Void, Never>?
    private var presentedAlerts: [String: Date] = [:]
    @Published public var isRefreshing: Bool = false
    @Published public var isOnline: Bool = true
    @Published public var lowBandwidth: Bool = false
    @Published public var offlineEmergencyMode = UserDefaults.standard.bool(forKey: SeismikAPIClient.emergencyModeKey)

    /// La red está disponible (el sistema la ve). Cambia sola: nadie la toca a mano.
    @Published public var hasSignal: Bool = true
    public var connectionLabel: String {
        if offlineEmergencyMode { return "Modo de emergencia · datos guardados" }
        if !hasSignal { return "Sin red · datos guardados" }
        if !isOnline { return "No se pudo sincronizar con Seismik" }
        if lowBandwidth { return "Conexión limitada · historial sincronizado" }
        return "Historial sincronizado"
    }
    /// La persona dejó el modo de emergencia fijo aunque haya señal.
    @AppStorage("seismik.emergency.pinned") public var emergencyPinned: Bool = false
    private let connectivity = ConnectivityMonitor()

    public func setOfflineEmergencyMode(_ enabled: Bool) {
        offlineEmergencyMode = enabled
        UserDefaults.standard.set(enabled, forKey: SeismikAPIClient.emergencyModeKey)
        if enabled { isOnline = false }
    }

    public func setEmergencyPinned(_ pinned: Bool) {
        emergencyPinned = pinned
        applyEmergencyMode()
    }

    private func signalChanged(_ reachable: Bool) {
        hasSignal = reachable
        applyEmergencyMode()
    }

    /// Enciende o apaga el modo según la señal y lo fijado. Al apagarlo se sincroniza lo que quedó pendiente.
    private func applyEmergencyMode() {
        let wanted = EmergencyModePolicy.isActive(hasSignal: hasSignal, pinned: emergencyPinned)
        guard wanted != offlineEmergencyMode else { return }
        setOfflineEmergencyMode(wanted)
        guard !wanted else { return }
        Task {
            await updateRegistration()
            await refreshData()
            await flushPendingReports()
            await syncMissedAlerts()
        }
    }

    /// «Buscar señal y sincronizar»: si el sistema ve red, apaga lo fijado y sincroniza; si no, lo dice.
    public func retryConnection() async -> Bool {
        guard hasSignal else { return false }
        if emergencyPinned { setEmergencyPinned(false) } else { applyEmergencyMode() }
        await refreshData()
        return true
    }
    private var lastRefreshAttempt = Date.distantPast
    private var refreshRequestedAgain = false
    @Published public var lastUpdated: Date?
    @Published public var isRegistered: Bool = false
    @Published public var pendingReportCount: Int = 0
    /// Mensaje de sincronización para la interfaz (reportes o alertas).
    @Published public var syncMessage: String?
    /// Motivo por el que el alta no pudo completarse, si aplica.
    @Published public var registrationIssue: String?
    /// Cuenta con sesión iniciada; Búsqueda de familiares la exige.
    @Published public var account: SeismikAccount?
    /// Aviso de edad para Familia: correo enviado o autorización del representante pendiente.
    @Published public var ageNotice: String?
    /// Sismo tras el cual la persona pidió avisar a su familia desde la alerta.
    @Published public var pendingFamilyCheckIn: SeismicEvent?
    /// Pestaña que la raíz debe mostrar, p. ej. Familia al tocar un aviso.
    @Published public var requestedTab: Int?
    /// Aumenta con cada aviso familiar recibido: la vista vuelve a cargar.
    @Published public var familyUpdates: Int = 0

    // Preferencias de filtrado y monitoreo
    @AppStorage("seismik.history_days") public var historyDays: Int = 7
    @AppStorage("seismik.min_magnitude") public var minMagnitude: Double = 2.5
    @AppStorage("seismik.alert_radius_km") public var alertRadiusKm: Double = 250.0
    @AppStorage("seismik.min_notification_magnitude") public var minimumNotificationMagnitude: Double = 4.0
    @AppStorage("seismik.include_preliminary") public var includePreliminaryEvents: Bool = true
    @AppStorage("seismik.receive_early_alerts") public var receiveEarlyAlerts: Bool = true
    @AppStorage("seismik.receive_official_updates") public var receiveOfficialUpdates: Bool = true
    @AppStorage("seismik.map_provider") public var mapProvider: String = "system"
    @AppStorage("seismik.app_map_type") public var appMapType: String = "standard"
    @AppStorage("seismik.crowdsourcing_enabled") public var crowdsourcingEnabled: Bool = false
    @AppStorage("seismik.precise_location") public var preciseLocationByDefault: Bool = false
    @AppStorage("seismik.history_sources") public var historySourcesRaw: String = "usgs_global,emsc_global,seismik_seedlink_preliminary"
    @AppStorage("seismik.emsc_history_migrated") private var emscHistoryMigrated: Bool = false
    /// La bienvenida con los permisos esenciales ya se mostró al menos una vez.
    @AppStorage("seismik.permissions_onboarded_v1") public var permissionsOnboarded: Bool = false
    /// La raíz presenta la bienvenida de permisos mientras esto sea verdadero.
    @Published public var showPermissionsOnboarding: Bool = false

    private let apiClient = SeismikAPIClient.shared
    private let locationManager = LocationManager.shared
    private let motion = MotionDetector.shared
    private var locationRegistration: AnyCancellable?
    /// App Check no admite dos obtenciones simultáneas durante el arranque.
    /// Centralizar el alta evita `ParallelWaitError` y registros intermitentes.
    private var registrationInProgress = false
    private var registrationPending = false

    public init() {
        if UserDefaults.standard.string(forKey: NativePrivacyAccess.sensorVersionKey) != NativePrivacyAccess.version {
            crowdsourcingEnabled = false
        }
        self.events = apiClient.cachedEvents()
        self.lastUpdated = apiClient.cachedEventsDate
        self.isOnline = false
        self.isRegistered = apiClient.isRegistered
        self.pendingReportCount = apiClient.pendingReportCount
        // Un perfil sin sesión en Keychain no sirve para hablar con el servidor.
        self.account = apiClient.accountSessionToken == nil ? nil : apiClient.signedInAccount
        // "system" y "osm" quedaron de versiones anteriores.
        mapProvider = MapProviderChoice.stored(mapProvider).rawValue
        // El SGC dejó de ser proveedor de la app; se retira de selecciones guardadas.
        let withoutSGC = historySourcesRaw.split(separator: ",").map(String.init).filter { $0 != "sgc_colombia" }
        if withoutSGC.count != historySourcesRaw.split(separator: ",").count {
            historySourcesRaw = withoutSGC.isEmpty
                ? "usgs_global,emsc_global,seismik_seedlink_preliminary"
                : withoutSGC.joined(separator: ",")
        }
        // Instalaciones existentes ya tenían una selección persistida. EMSC se
        // incorpora una sola vez; si la persona lo desactiva después, no vuelve.
        if !emscHistoryMigrated {
            let sources = Set(historySourcesRaw.split(separator: ",").map(String.init))
            historySourcesRaw = (sources.union(["emsc_global"])).sorted().joined(separator: ",")
            emscHistoryMigrated = true
        }
        locationRegistration = locationManager.$userCoordinate
            .compactMap { $0 }
            .first()
            .sink { [weak self] _ in
                Task { @MainActor in
                    await self?.updateRegistration()
                    await self?.refreshData()
                }
            }
        // El modo de emergencia ya no se hereda de la última vez: arranca sólo si la persona lo fijó, y la señal
        // lo enciende o lo apaga a partir de ahí.
        let pinned = emergencyPinned
        UserDefaults.standard.set(pinned, forKey: SeismikAPIClient.emergencyModeKey)
        offlineEmergencyMode = pinned
        connectivity.onChange = { [weak self] reachable in self?.signalChanged(reachable) }
        connectivity.start()
        Task {
            // La ubicación se pide sólo al centrar el mapa, compartirla o
            // enviar un reporte. Al arrancar se registra la zona global.
            locationManager.startUpdating()
            await updateRegistration()
            await refreshData()
            await flushPendingReports()
            await syncMissedAlerts()
            syncCrowdsourcing()
        }
    }

    /// Sincroniza el registro de este dispositivo y las preferencias con el servidor.
    ///
    /// El umbral de magnitud y el radio viven en el servidor: sin volver a
    /// registrar el dispositivo, un cambio de preferencia no llegaría al
    /// despachador y la persona seguiría recibiendo lo mismo que antes.
    public func updateRegistration() async {
        guard NativePrivacyAccess.isAuthorized() else { motion.stop(); return }
        guard !registrationInProgress else {
            // APNs/preferences may change while App Check or registration is awaiting.
            registrationPending = true
            return
        }
        registrationInProgress = true
        defer {
            registrationInProgress = false
            if registrationPending {
                registrationPending = false
                Task { await updateRegistration() }
            }
        }
        let coordinate = locationManager.userCoordinate
        // El despachador decide con este dato si el aviso puede sonar como
        // alerta crítica; enviarlo fijo en falso lo desactivaba siempre.
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        let criticalAllowed = settings.criticalAlertSetting == .enabled
        do {
            let registered = try await apiClient.registerDevice(
                latitude: coordinate?.latitude,
                longitude: coordinate?.longitude,
                zoneId: coordinate == nil ? "global" : nil,
                receiveEarlyAlerts: receiveEarlyAlerts,
                receiveOfficialUpdates: receiveOfficialUpdates,
                minimumNotificationMagnitude: minimumNotificationMagnitude,
                alertRadiusKm: alertRadiusKm,
                criticalAlertsAuthorized: criticalAllowed
            )
            self.isRegistered = registered
            self.registrationIssue = registered ? nil : "El servidor no aceptó el registro."
            if registered, account != nil {
                // Cada registro puede traer un token APNs nuevo: la cuenta debe
                // apuntar a este iPhone para recibir los avisos de la familia.
                await linkDeviceToAccount()
            }
        } catch let error as SeismikAPIError {
            // Un token en Keychain no prueba que la sesión siga vigente en
            // Redis. Marcarlo como registrado ocultaba el problema y hacía
            // que módulos como Familia mostraran un 401 técnico.
            self.isRegistered = false
            // Al arrancar es normal: APNs entrega el token unos instantes
            // después y AppDelegate vuelve a llamar aquí.
            self.registrationIssue = error.registrationMessage
        } catch {
            // Los errores del sistema (Firebase, Keychain, red) llegan en inglés
            // y con dominios técnicos que a nadie le dicen qué hacer.
            self.isRegistered = false
            self.registrationIssue = SeismikAPIError.malformedResponse.registrationMessage
        }
    }

    /// Reenvía los reportes guardados sin conexión.
    public func flushPendingReports() async {
        let result = await apiClient.flushPendingReports()
        pendingReportCount = result.remaining
        if result.lastError == "Hay reportes antiguos guardados pendientes de revisión." {
            syncMessage = result.lastError
        } else if result.sent > 0 {
            syncMessage = result.sent == 1
                ? "Se envió 1 reporte guardado sin conexión."
                : "Se enviaron \(result.sent) reportes guardados sin conexión."
        } else if result.remaining > 0 {
            syncMessage = result.remaining == 1
                ? "1 reporte espera conexión para enviarse."
                : "\(result.remaining) reportes esperan conexión para enviarse."
        } else if result.changed {
            syncMessage = nil
        }
    }

    /// Recupera las alertas emitidas mientras el teléfono estuvo sin conexión.
    public func syncMissedAlerts() async {
        let missed = await apiClient.fetchMissedAlerts()
        guard !missed.isEmpty else { return }
        let known = Set(events.flatMap { [$0.id] + $0.relatedEventIds })
        let added = missed.filter { !known.contains($0.id) }
        guard !added.isEmpty else { return }
        events = (added + events)
            .sorted { ($0.detectedAt ?? .distantPast) > ($1.detectedAt ?? .distantPast) }
        syncMessage = added.count == 1
            ? "Se recuperó 1 alerta recibida sin conexión."
            : "Se recuperaron \(added.count) alertas recibidas sin conexión."
    }

    /// Arranca o detiene la detección colaborativa según la preferencia.
    public func syncCrowdsourcing() {
        motion.stop()
        guard isRegistered else { return }
        let desired = crowdsourcingEnabled
            && UserDefaults.standard.string(forKey: NativePrivacyAccess.sensorVersionKey) == NativePrivacyAccess.version
            && NativePrivacyAccess.permits("collaborative_detection")
        Task {
            do {
                try await apiClient.syncPrivacyChoices(enabled: desired)
                if desired, crowdsourcingEnabled, NativePrivacyAccess.permits("collaborative_detection"),
                   UIApplication.shared.applicationState == .active { motion.start() }
            } catch {
                motion.stop()
                syncMessage = "No se pudo confirmar la participación voluntaria; los sensores siguen apagados."
            }
        }
    }

    /// Aplica un cambio de preferencias de alerta: lo persiste en el servidor.
    public func applyAlertPreferences() async {
        await updateRegistration()
        syncCrowdsourcing()
    }

    /// Decide si la pantalla de bienvenida con los permisos esenciales debe verse: en el primer arranque y mientras
    /// la persona no haya decidido (ni concedido ni negado) las notificaciones o la ubicación. Si ya negó alguno,
    /// no se le insiste: se le dice dónde cambiarlo desde Configuración.
    public func evaluatePermissionsOnboarding() async {
        // Sin funciones personales no se piden notificaciones ni ubicación.
        guard NativePrivacyAccess.isAuthorized() else { showPermissionsOnboarding = false; return }
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        let notificationsUndecided = settings.authorizationStatus == .notDetermined
        let locationUndecided = LocationManager.shared.authorizationStatus == .notDetermined
        showPermissionsOnboarding = !permissionsOnboarded || notificationsUndecided || locationUndecided
    }

    /// Pide lo esencial de una vez, en este orden: notificaciones (con alertas críticas) y ubicación. El sistema
    /// muestra sus propios diálogos; las alertas críticas aparecen como una segunda pregunta justo después.
    public func requestEssentialPermissions() async {
        _ = await requestNotificationPermission()
        LocationManager.shared.requestPermission()
        finishPermissionsOnboarding()
    }

    public func finishPermissionsOnboarding() {
        permissionsOnboarded = true
        showPermissionsOnboarding = false
    }

    /// Solicita permisos de aviso. Se hace al primer arranque desde la bienvenida y, después, desde Configuración.
    /// APNs ya se registró en AppDelegate sin mostrar este diálogo.
    public func requestNotificationPermission() async -> UNAuthorizationStatus {
        let center = UNUserNotificationCenter.current()
        let granted = try? await center.requestAuthorization(
            options: [.alert, .sound, .badge, .criticalAlert]
        )
        if granted == true {
            await updateRegistration()
        }
        let settings = await center.notificationSettings()
        return settings.authorizationStatus
    }

    /// Actualiza el catálogo de sismos y estaciones desde la red.
    public func refreshData() async {
        if offlineEmergencyMode { return }
        guard !isRefreshing else { refreshRequestedAgain = true; return }
        lastRefreshAttempt = Date()
        isRefreshing = true
        HapticManager.light()
        defer {
            isRefreshing = false
            if refreshRequestedAgain {
                refreshRequestedAgain = false
                Task { await refreshData() }
            }
        }

        // Sin funciones personales: los últimos sismos públicos, sin registrar el
        // teléfono ni usar su ubicación.
        guard NativePrivacyAccess.isAuthorized() else {
            do {
                let publicEvents = try await apiClient.fetchPublicEvents()
                self.events = publicEvents.sorted {
                    ($0.detectedAt ?? Date.distantPast) > ($1.detectedAt ?? Date.distantPast)
                }
                self.isOnline = true
                self.lastUpdated = Date()
            } catch {
                if self.events.isEmpty { self.events = apiClient.cachedEvents() }
                self.isOnline = false
            }
            return
        }

        do {
            // El historial es el dato esencial. Antes se esperaba también la
            // capa de estaciones: una demora o fallo de ese endpoint dejaba
            // la interfaz en "Reconectando" aunque los sismos sí llegaran.
            let newEvents = try await apiClient.fetchRecentEvents(
                sources: historySourceIds,
                days: historyDays,
                minimumMagnitude: minMagnitude
            )
            let filtered = includePreliminaryEvents ? newEvents : newEvents.filter { !$0.isPreliminary }
            // Se asigna aunque venga vacío: si el filtro actual no deja ningún
            // sismo, la lista debe quedar vacía en vez de conservar la anterior.
            self.events = filtered.sorted {
                ($0.detectedAt ?? Date.distantPast) > ($1.detectedAt ?? Date.distantPast)
            }
            self.isOnline = true
            self.isRegistered = apiClient.isRegistered
            self.lastUpdated = Date()
            HapticManager.selection()
        } catch {
            // Sin red se muestra la última lista buena, pero marcada como no
            // sincronizada: antes decía «Sincronizado» con sismos de hace días.
            if self.events.isEmpty {
                let cached = apiClient.cachedEvents()
                let filtered = includePreliminaryEvents ? cached : cached.filter { !$0.isPreliminary }
                self.events = filtered.sorted {
                    ($0.detectedAt ?? Date.distantPast) > ($1.detectedAt ?? Date.distantPast)
                }
            }
            self.isOnline = false
        }

        lowBandwidth = apiClient.lowBandwidth
        await flushPendingReports()
        await syncMissedAlerts()

        // La capa de estaciones es enriquecimiento visual, nunca una razón
        // para impedir que se vea el historial o los reportes oficiales.
        do {
            let newStations = try await apiClient.fetchStations()
            if !newStations.isEmpty { self.stations = newStations }
        } catch {
            // Se conservan las últimas estaciones conocidas y el catálogo
            // permanece utilizable aunque SeedLink o su índice estén lentos.
        }

    }

    // MARK: - Cuenta y familia
    public func refreshIfStale() async {
        guard !isRefreshing else { return }
        let interval: TimeInterval = lowBandwidth ? 180 : 60
        if Date().timeIntervalSince(lastRefreshAttempt) >= interval {
            await refreshData()
        }
    }

    /// Guarda la cuenta recién iniciada y asocia este iPhone a ella. El círculo
    /// que el teléfono tenía antes de exigir cuenta pasa a la persona.
    public func accountDidSignIn(_ newAccount: SeismikAccount) async {
        account = newAccount
        // Registration must finish before the account points at this phone.
        await updateRegistration()
        familyUpdates += 1
        await checkAgeSignal()
    }

    /// Edad que la persona decide compartir con Apple (iOS 26+), como máximo cada
    /// 30 días. Si el rango indica menos de 18 años, el servidor pide verificar la
    /// edad con Didit por correo. Usa la capacidad «Declared Age Range».
    public func checkAgeSignal() async {
        guard let uid = account?.uid, NativePrivacyAccess.isAuthorized() else { return }
        let digest = SHA256.hash(data: Data(uid.utf8)).map { String(format: "%02x", $0) }.joined().prefix(16)
        let key = "age_signal.checked.\(digest)"
        if let last = UserDefaults.standard.object(forKey: key) as? Date, Date().timeIntervalSince(last) < 30 * 86_400 { return }
        #if canImport(DeclaredAgeRange)
        if #available(iOS 26.0, *) {
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            guard var controller = scenes.flatMap(\.windows).first(where: \.isKeyWindow)?.rootViewController else { return }
            while let presented = controller.presentedViewController { controller = presented }
            var status = "unavailable"
            var under18: Bool?
            do {
                switch try await AgeRangeService.shared.requestAgeRange(ageGates: 18, in: controller) {
                case .sharing(let range):
                    status = "shared"
                    // Del rango solo se conserva si es menor o no; el valor nunca sale del teléfono.
                    under18 = (range.upperBound ?? Int.max) < 18
                case .declinedSharing:
                    status = "not_shared"
                @unknown default:
                    status = "unavailable"
                }
            } catch {
                status = "unavailable"  // Cuenta no apta, sin red o sin la capacidad.
            }
            // Solo se informa al servidor si el resultado cambió desde la última vez, o si hay un
            // indicio de menor (para que el aviso de confirmar la edad siga vigente).
            let outcome = under18 == true ? "minor" : (under18 == false ? "adult" : "unshared")
            let lastKey = "age_signal.last.\(digest)"
            if outcome != "minor", UserDefaults.standard.string(forKey: lastKey) == outcome {
                UserDefaults.standard.set(Date(), forKey: key)
                return
            }
            do {
                let result = try await apiClient.sendAgeSignal(status: status, under18: under18)
                UserDefaults.standard.set(outcome, forKey: lastKey)
                UserDefaults.standard.set(Date(), forKey: key)
                if result.minor {
                    ageNotice = "Para usar Familia necesitas la autorización de tu representante. Pídela desde myaccount.seismik.org."
                } else if result.ageCheckRequired {
                    ageNotice = "Confirma tu edad para seguir usando Familia. Te enviamos un correo con el enlace."
                }
            } catch {
                // Sin red: se reintenta la próxima vez.
            }
        }
        #endif
    }

    public func signOutAccount() async {
        // Sin esto el teléfono seguiría recibiendo los avisos de la familia.
        try? await apiClient.unlinkDeviceFromAccount()
        try? await apiClient.revokeAccountSession()
        try? apiClient.signOutAccount()
        account = nil
        pendingFamilyCheckIn = nil
    }

    /// La sesión venció en el servidor: hay que volver a iniciar sesión.
    public func accountSessionExpired() {
        try? apiClient.signOutAccount()
        account = nil
    }

    /// La persona tocó «Avisar a mi familia» en la alerta de un sismo.
    public func requestFamilyCheckIn(for event: SeismicEvent) {
        dismissAlert()
        pendingFamilyCheckIn = event
        requestedTab = 3
    }

    private func linkDeviceToAccount() async {
        guard account != nil, apiClient.isRegistered else { return }
        do {
            try await apiClient.linkDeviceToAccount()
        } catch let error as SeismikAPIError where error.isAccountSessionRejected {
            accountSessionExpired()
        } catch {
            // Sin registro todavía: se reintenta tras el próximo alta.
        }
    }

    /// Selecciona un sismo para desplegar su vista de detalle.
    public func selectEvent(_ event: SeismicEvent?) {
        withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
            self.selectedEvent = event
        }
        if event != nil {
            HapticManager.light()
        }
    }

    /// Descarta la alerta sísmica en pantalla.
    public func dismissAlert() {
        closeAlert()
        HapticManager.light()
    }

    private func closeAlert() {
        alertCloseTask?.cancel()
        alertCloseTask = nil
        alertDeadline = nil
        AlertSoundPlayer.shared.stop()
        withAnimation(.easeOut(duration: 0.25)) {
            self.activeAlert = nil
        }
    }

    func expireAlertIfNeeded() {
        if let alertDeadline, alertDeadline <= Date() { closeAlert() }
    }

    private func showAlert(_ event: SeismicEvent, receivedAt: Date, candidateId: String? = nil) -> Bool {
        let now = Date()
        let deadline = receivedAt.addingTimeInterval(30)
        presentedAlerts = presentedAlerts.filter { $0.value > now }
        let identifiers = [event.id, candidateId].compactMap { $0 }.filter { !$0.isEmpty }
        guard deadline > now else { return false }
        if identifiers.contains(where: { presentedAlerts[$0] != nil }) { return false }
        for id in identifiers { presentedAlerts[id] = now.addingTimeInterval(3600) }
        closeAlert()
        alertDeadline = deadline
        selectedEvent = nil
        activeAlert = event
        alertCloseTask = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: UInt64(max(0, deadline.timeIntervalSinceNow) * 1_000_000_000))
            } catch { return }
            self?.closeAlert()
        }
        HapticManager.heavy()
        return true
    }

    /// Convierte el contenido APNs en estado visible. Las alertas tempranas se
    /// muestran de inmediato; una actualización oficial se abre como detalle.
    @discardableResult
    public func handleRemoteNotification(
        _ userInfo: [AnyHashable: Any],
        opened: Bool = false,
        receivedAt: Date? = nil
    ) -> Bool {
        // Un aviso familiar no es un sismo: interpretarlo como tal lo metía en
        // el historial como un evento sin coordenadas.
        if (userInfo["type"] as? String) == "family_status" {
            familyUpdates += 1
            if opened { requestedTab = 3 }
            return true
        }
        guard let event = SeismicEvent(notificationUserInfo: userInfo) else {
            Task { await refreshData() }
            return true
        }
        // Un simulacro suena como una alerta real, pero no entra en el historial.
        if !event.isDrill, !events.contains(where: { $0.id == event.id || $0.relatedEventIds.contains(event.id) }) {
            events.insert(event, at: 0)
        }
        let critical = SeismikNotificationPresenter.shouldPresentAlarm(for: event)
        if critical, let receivedAt, receivedAt.addingTimeInterval(30) > Date() {
            return showAlert(event, receivedAt: receivedAt, candidateId: userInfo["candidate_event_id"] as? String)
        } else if opened || !critical {
            if opened { requestedTab = 0 }
            selectedEvent = event
        }
        return !critical
    }

    /// Dispara una simulación de alerta de emergencia para pruebas del usuario.
    public func runAlertSimulation() {
        let testEvent = SeismicEvent(
            id: "test-sim-\(Int(Date().timeIntervalSince1970))",
            place: "Epicentro simulado · Pruebas de Alerta",
            magnitude: 6.4,
            depthKm: 18.0,
            latitude: locationManager.userCoordinate?.latitude ?? 4.65,
            longitude: locationManager.userCoordinate?.longitude ?? -74.05,
            detectedAt: Date(),
            sourceId: "seismik_test",
            agency: "Simulacro Seismik",
            isPreliminary: false,
            intensityMmi: 7,
            tsunamiWarning: false
        )
        if showAlert(testEvent, receivedAt: Date()) {
            AlertSoundPlayer.shared.playSiren()
        }
    }

    /// Identificador único persistente de este dispositivo.
    public var deviceId: String {
        apiClient.deviceId
    }

    /// Verifica si una fuente geológica está activa en los filtros.
    public func isSourceActive(_ sourceKey: String) -> Bool {
        let items = historySourcesRaw.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        return items.contains(sourceKey)
    }

    /// Alterna la inclusión de una fuente geológica en el historial.
    public func toggleSource(_ sourceKey: String) {
        var items = historySourcesRaw.split(separator: ",").map { String($0.trimmingCharacters(in: .whitespaces)) }
        if let idx = items.firstIndex(of: sourceKey) {
            items.remove(at: idx)
        } else {
            items.append(sourceKey)
        }
        historySourcesRaw = items.joined(separator: ",")
        HapticManager.selection()
        Task { await refreshData() }
    }

    private var historySourceIds: [String] {
        var items = historySourcesRaw
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        if includePreliminaryEvents {
            if !items.contains("seismik_seedlink_preliminary") {
                items.append("seismik_seedlink_preliminary")
            }
        } else {
            items.removeAll { $0 == "seismik_seedlink_preliminary" }
        }
        items.removeAll { $0 == "sgc_colombia" }
        if items.isEmpty { return ["usgs_global", "emsc_global"] }
        return Array(Set(items)).sorted()
    }

    /// Alterna cíclicamente el estilo del mapa nativo entre Estándar, Satélite e Híbrido.
    public func cycleMapType() {
        switch appMapType {
        case "standard": appMapType = "satellite"
        case "satellite": appMapType = "hybrid"
        default: appMapType = "standard"
        }
        HapticManager.selection()
    }
}

