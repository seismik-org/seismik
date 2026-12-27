import Foundation
import CryptoKit
import FirebaseAppCheck
import FirebaseCore
import AuthenticationServices
import GoogleSignIn
import UIKit

public struct SeismikAccount: Codable, Equatable {
    public let uid: String
    public let email: String
    public let name: String
}

/// Inicio de sesión web seguro: el proveedor nunca entrega sus tokens a la
/// app. `auth.seismik.org` devuelve un código de un solo uso al esquema propio.
@MainActor
public final class SeismikOAuthSignIn: NSObject, ASWebAuthenticationPresentationContextProviding {
    public static let shared = SeismikOAuthSignIn()
    private var session: ASWebAuthenticationSession?

    public func start(
        provider: String,
        completion: @escaping (Result<SeismikAccount, Error>) -> Void
    ) {
        if provider == "google", startWithGoogle(completion: completion) {
            return
        }
        // PKCE generado aquí: el servidor sólo canjea el código con este
        // verificador, así que otra app que declare `seismik://` no puede usarlo.
        let verifier = Self.makeVerifier()
        var components = URLComponents(string: "https://auth.seismik.org/v1/oauth/authorize")!
        components.queryItems = [
            URLQueryItem(name: "provider", value: provider),
            URLQueryItem(name: "origin", value: "app"),
            URLQueryItem(name: "app_challenge", value: Self.challenge(for: verifier)),
        ]
        let flow = ASWebAuthenticationSession(
            url: components.url!, callbackURLScheme: "seismik"
        ) { [weak self] callbackURL, error in
            self?.session = nil
            if let error {
                completion(.failure(error))
                return
            }
            let items = callbackURL.flatMap {
                URLComponents(url: $0, resolvingAgainstBaseURL: false)?.queryItems
            } ?? []
            // Cerrar la hoja de Apple vuelve con `error=cancelled`: se trata
            // igual que cancelar la hoja del navegador, sin mostrar un error.
            if items.contains(where: { $0.name == "error" }) {
                completion(.failure(ASWebAuthenticationSessionError(.canceledLogin)))
                return
            }
            guard let code = items.first(where: { $0.name == "code" })?.value,
                  !code.isEmpty else {
                completion(.failure(SeismikAPIError.malformedResponse))
                return
            }
            Task {
                do {
                    let account = try await SeismikAPIClient.shared.exchangeMobileOAuthCode(
                        code, verifier: verifier
                    )
                    completion(.success(account))
                } catch {
                    completion(.failure(error))
                }
            }
        }
        flow.presentationContextProvider = self
        flow.prefersEphemeralWebBrowserSession = false
        session = flow
        if !flow.start() {
            completion(.failure(SeismikAPIError.malformedResponse))
        }
    }

    private func startWithGoogle(
        completion: @escaping (Result<SeismikAccount, Error>) -> Void
    ) -> Bool {
        guard Bundle.main.object(forInfoDictionaryKey: "GIDClientID") != nil,
              let presenter = presentingViewController() else {
            return false
        }
        GIDSignIn.sharedInstance.signIn(withPresenting: presenter) { result, error in
            if let error {
                let cancelled = (error as NSError).code == GIDSignInError.canceled.rawValue
                completion(.failure(cancelled ? ASWebAuthenticationSessionError(.canceledLogin) : error))
                return
            }
            guard let idToken = result?.user.idToken?.tokenString else {
                completion(.failure(SeismikAPIError.malformedResponse))
                return
            }
            Task { @MainActor in
                do {
                    let account = try await SeismikAPIClient.shared.signInWithGoogle(idToken: idToken)
                    completion(.success(account))
                } catch {
                    completion(.failure(error))
                }
            }
        }
        return true
    }

    private func presentingViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        var controller = scenes.flatMap(\.windows).first(where: \.isKeyWindow)?.rootViewController
        while let presented = controller?.presentedViewController {
            controller = presented
        }
        return controller
    }

    /// Verificador PKCE de 64 caracteres base64url (RFC 7636).
    static func makeVerifier() -> String {
        // En plataformas de Apple el generador del sistema es criptográfico.
        var generator = SystemRandomNumberGenerator()
        let bytes = (0..<48).map { _ in UInt8.random(in: .min ... .max, using: &generator) }
        return base64URL(Data(bytes))
    }

    static func challenge(for verifier: String) -> String {
        base64URL(Data(SHA256.hash(data: Data(verifier.utf8))))
    }

    private static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    public func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.first?.windows.first(where: { $0.isKeyWindow })
            ?? ASPresentationAnchor()
    }
}

public struct FamilyChatMessage: Codable, Identifiable, Equatable {
    public var recipientId: String? = nil
    public let messageId: String
    public let senderId: String
    public let displayName: String
    public let text: String
    public let createdAt: String
    public let acceptedAt: String
    public let expiresAt: String
    public let isYou: Bool
    public var id: String { messageId + senderId }
    enum CodingKeys: String, CodingKey {
        case text
        case recipientId = "recipient_id"
        case messageId = "message_id", senderId = "sender_id", displayName = "display_name"
        case createdAt = "created_at", acceptedAt = "accepted_at", expiresAt = "expires_at", isYou = "is_you"
    }
}

public struct PendingFamilyMessage: Codable, Identifiable, Equatable {
    public var recipientId: String? = nil
    public let messageId: String
    public let circleId: String
    public let senderId: String
    public let text: String
    public let createdAt: String
    public var id: String { messageId }
    enum CodingKeys: String, CodingKey {
        case text
        case recipientId = "recipient_id"
        case messageId = "message_id", circleId = "circle_id", senderId = "sender_id", createdAt = "created_at"
    }
}

public struct FamilyLocation: Codable, Equatable {
    public let latitude: Double
    public let longitude: Double
    public let precision: String
    public let expiresAt: String
    public var source: String? = nil

    enum CodingKeys: String, CodingKey {
        case latitude, longitude, precision, source
        case expiresAt = "expires_at"
    }
}

/// Último aviso de un integrante tras un sismo.
public struct FamilyStatus: Codable, Equatable {
    public let status: String
    public let message: String?
    public let eventId: String?
    public let reportedAt: String?

    public var needsHelp: Bool { status == "need_help" }

    enum CodingKeys: String, CodingKey {
        case status, message
        case eventId = "event_id"
        case reportedAt = "reported_at"
    }
}

public struct FamilyMember: Codable, Identifiable, Equatable {
    public let memberId: String?
    public let displayName: String
    public let isYou: Bool
    public let isOwner: Bool?
    public let location: FamilyLocation?
    public let status: FamilyStatus?
    public var id: String { memberId ?? "\(displayName)-\(isYou)" }

    enum CodingKeys: String, CodingKey {
        case memberId = "member_id"
        case displayName = "display_name"
        case isYou = "is_you"
        case isOwner = "is_owner"
        case location, status
    }
}

public struct FamilyCircle: Codable, Equatable {
    public let circleId: String
    public let circleName: String
    /// Sólo quien creó el círculo puede invitar.
    public let isOwner: Bool?
    public let members: [FamilyMember]
    public var automaticLocationSharing: Bool? = nil

    enum CodingKeys: String, CodingKey {
        case circleId = "circle_id"
        case circleName = "circle_name"
        case isOwner = "is_owner"
        case members
        case automaticLocationSharing = "automatic_location_sharing"
    }
}

/// Errores del cliente que la interfaz necesita distinguir.
public enum SeismikAPIError: LocalizedError {
    /// APNs todavía no entregó el token del dispositivo.
    case pushTokenUnavailable
    /// El servidor rechazó la petición.
    case rejected(status: Int, message: String)
    case malformedResponse
    /// Búsqueda de familiares exige iniciar sesión.
    case accountRequired

    /// A device session rotates at registration; it is not the person's account.
    public var isAccountSessionRejected: Bool {
        guard case let .rejected(status, message) = self else { return false }
        return status == 401 && message.contains("Account session")
    }

    public var isDeviceSessionRejected: Bool {
        guard case let .rejected(status, _) = self else { return false }
        return status == 401 && !isAccountSessionRejected
    }

    /// 408 y 429 son transitorios; el resto de los 4xx indica un contrato
    /// inválido y reintentarlo sólo repetiría el rechazo.
    public var isPermanent: Bool {
        switch self {
        case .pushTokenUnavailable:
            return false
        case .malformedResponse, .accountRequired:
            return true
        case let .rejected(status, _):
            return (400..<500).contains(status) && status != 408 && status != 429
        }
    }

    public var errorDescription: String? {
        switch self {
        case .pushTokenUnavailable:
            return "El token de notificaciones todavía no está disponible."
        case let .rejected(status, message):
            return "El servidor respondió \(status): \(message)"
        case .malformedResponse:
            return "La respuesta del servidor no tiene el formato esperado."
        case .accountRequired:
            return "Inicia sesión para usar Búsqueda de familiares."
        }
    }

    /// Por qué el registro no terminó, dicho para la persona: los errores del
    /// sistema llegaban en inglés, con dominios como Firebase y códigos HTTP.
    public var registrationMessage: String {
        switch self {
        case .pushTokenUnavailable:
            return "Esperando el permiso de notificaciones de iOS."
        case let .rejected(status, _) where status == 401 || status == 403:
            return "El servidor no reconoció este iPhone. Se reintentará automáticamente."
        case .rejected:
            return "El servidor no está disponible en este momento. Se reintentará automáticamente."
        case .malformedResponse, .accountRequired:
            return "No se pudo registrar este iPhone para alertas. Se reintentará automáticamente."
        }
    }
}

/// Resultado de enviar un reporte ciudadano.
public enum ReportSubmission: Equatable {
    case sent(duplicate: Bool)
    /// Sin red: quedó guardado y se reenviará solo.
    case queued
}

/// Cliente de red nativo en Swift con async/await para la API de Seismik.
/// Maneja autenticación segura de sesión en Keychain, registro de dispositivo,
/// firma criptográfica HMAC de reportes y persistencia local de contingencia.
final class AdaptiveTransferNative {
    private let lock = NSLock()
    private var slow = false
    private var fast = 0
    var constrained: Bool { lock.withLock { slow } }
    var eventLimit: Int { lock.withLock { slow ? 30 : (fast >= 2 ? 200 : 50) } }
    var timeout: TimeInterval { constrained ? 40 : 25 }
    func succeeded(seconds: Double, bytes: Int) {
        lock.withLock {
            if seconds >= 5 || (bytes >= 8192 && seconds > 1 && Double(bytes)/seconds < 8000) {
                slow = true; fast = 0
            } else if seconds < 3 {
                fast += 1
                if fast >= 3 { slow = false }
            } else { fast = 0 }
        }
    }
    func failed() { lock.withLock { slow = true; fast = 0 } }
}

public final class SeismikAPIClient {
    public static let shared = SeismikAPIClient()

    private let baseURL: URL
    private let session: URLSession
    private let keychain: KeychainStore
    private let queue = OfflineReportQueue.shared
    private let encoder = JSONEncoder()
    let transfer = AdaptiveTransferNative()
    public var lowBandwidth: Bool { transfer.constrained }
    static let emergencyModeKey = "seismik.emergency.offline_mode"
    public var offlineEmergencyMode: Bool { UserDefaults.standard.bool(forKey: Self.emergencyModeKey) }
    public var cachedEventsDate: Date? { UserDefaults.standard.object(forKey: "seismik.events_cached_at") as? Date }
    private static let stationsCacheKey = "seismik.native.stations.cache"
    private static let stationsCacheDateKey = "seismik.native.stations.date"

    private static let sessionTokenKey = "seismik.device_session_token"
    private static let crowdTokenKey = "seismik.crowd_token"
    private static let eventCacheKey = "seismik.cached_events_json"
    private static let alertCursorKey = "seismik.alert_cursor"
    private static let accountSessionKey = "seismik.account_session_token"
    private static let accountProfileKey = "seismik.account_profile"

    static let defaultBaseURL = URL(string: "https://api.seismik.org")!

    /// La URL de la API llega de Info.plist, que la toma de un .xcconfig. Allí
    /// `//` inicia un comentario: `https://api.seismik.org` quedaba como
    /// `https:` y ninguna petición salía del iPhone. Sólo se acepta una URL
    /// https con dominio; cualquier otra cosa usa la API de producción.
    static func resolveBaseURL(configured: String?) -> URL {
        guard let raw = configured?.trimmingCharacters(in: .whitespacesAndNewlines),
              let url = URL(string: raw),
              url.scheme?.lowercased() == "https",
              let host = url.host, !host.isEmpty else {
            return defaultBaseURL
        }
        return url
    }

    init(baseURL: URL? = nil, session: URLSession? = nil, keychain: KeychainStore = .shared) {
        let configuredURL = Bundle.main.object(forInfoDictionaryKey: "SeismikAPIBaseURL") as? String
        self.baseURL = baseURL ?? Self.resolveBaseURL(configured: configuredURL)
        self.keychain = keychain
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 40.0
        config.timeoutIntervalForResource = 60.0
        config.httpAdditionalHeaders = [
            "Accept": "application/json",
            "Accept-Encoding": "gzip",
            "Content-Type": "application/json",
            "User-Agent": "Seismik-iOS-Native/1.0.0"
        ]
        self.session = session ?? URLSession(configuration: config)
    }

    /// País del dispositivo en ISO alpha-2. El backend exige dos letras, así
    /// que una región ausente cae a CO en lugar de romper el registro.
    public static var deviceCountryCode: String {
        let region = Locale.current.regionCode ?? "ZZ"
        return region.count == 2 ? region.uppercased() : "ZZ"
    }

    /// Identificador único y persistente de la instalación del dispositivo.
    public var deviceId: String {
        let key = "seismik.device_id"
        if let existing = UserDefaults.standard.string(forKey: key), !existing.isEmpty {
            return existing
        }
        let newId = UUID().uuidString
        UserDefaults.standard.set(newId, forKey: key)
        return newId
    }

    /// Token de sesión activa en Keychain.
    public var deviceSessionToken: String? {
        try? keychain.string(for: Self.sessionTokenKey)
    }

    /// Token secreto crowd para firma HMAC de reportes sísmicos.
    public var crowdToken: String? {
        try? keychain.string(for: Self.crowdTokenKey)
    }

    public var signedInAccount: SeismikAccount? {
        guard let data = UserDefaults.standard.data(forKey: Self.accountProfileKey) else { return nil }
        return try? JSONDecoder().decode(SeismikAccount.self, from: data)
    }

    /// Sesión de la cuenta Seismik en Keychain, o `nil` sin inicio de sesión.
    public var accountSessionToken: String? {
        guard let token = try? keychain.string(for: Self.accountSessionKey), !token.isEmpty else {
            return nil
        }
        return token
    }

    /// Indica si el dispositivo cuenta con credenciales válidas registradas.
    public var isRegistered: Bool {
        guard let token = deviceSessionToken, !token.isEmpty else { return false }
        return true
    }

    /// Token APNs del dispositivo, o `nil` mientras Apple no lo entrega.
    ///
    /// Antes se devolvía una cadena de ceros cuando faltaba. Eso registraba el
    /// dispositivo con un destino inexistente: el alta parecía correcta y las
    /// alertas nunca llegaban, sin ningún síntoma visible.
    public var apnsToken: String? {
        let stored = UserDefaults.standard.string(forKey: "seismik.apns_device_token")
        guard let token = stored, !token.isEmpty else { return nil }
        return token
    }

    // MARK: - Registro del Dispositivo

    /// Registra la instalación en el backend Seismik y guarda los tokens en Keychain.
    @discardableResult
    public func registerDevice(
        latitude: Double? = nil,
        longitude: Double? = nil,
        zoneId: String? = "global",
        countryCode: String = SeismikAPIClient.deviceCountryCode,
        receiveEarlyAlerts: Bool = true,
        receiveOfficialUpdates: Bool = true,
        minimumNotificationMagnitude: Double = 4.0,
        alertRadiusKm: Double = 250.0,
        criticalAlertsAuthorized: Bool = false
    ) async throws -> Bool {
        guard NativePrivacyAccess.isAuthorized() else {
            throw SeismikAPIError.rejected(status: 403, message: "Revisa primero la autorización de las funciones personales")
        }
        let integrityToken: String
        do {
            integrityToken = try await currentAppCheckToken()
        } catch {
            // Sin token App Check (p. ej. DeviceCheck aún no configurado en
            // Firebase) el iPhone no llegaba al servidor: sin registro no hay
            // alertas ni Familia. Como el cliente Android en beta, se envía un
            // marcador no verificado. El servidor lo acepta sólo mientras no
            // exija App Check; con la verificación activa lo rechaza con 401.
            integrityToken = Self.unverifiedIntegrityMarker
        }
        let url = baseURL.appendingPathComponent("v1/devices/register")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        if UserDefaults.standard.string(forKey: NativePrivacyAccess.modeKey) == "parental",
           let credential = try keychain.string(for: NativePrivacyAccess.credentialKey) {
            request.setValue(credential, forHTTPHeaderField: "X-Seismik-Parental-Authorization")
        }

        var registrationPayload: [String: Any] = [
            "device_id": deviceId,
            "platform": "ios",
            "privacy_access_mode": UserDefaults.standard.string(forKey: NativePrivacyAccess.modeKey) ?? "adult",
            "privacy_access_version": NativePrivacyAccess.version,
            "country_code": countryCode.uppercased(),
            "critical_alerts_authorized": criticalAlertsAuthorized,
            "receive_early_alerts": receiveEarlyAlerts,
            "receive_official_updates": receiveOfficialUpdates,
            "minimum_notification_magnitude": minimumNotificationMagnitude,
            "alert_radius_km": alertRadiusKm,
            "locale": String(Locale.current.identifier.prefix(16)),
            "app_attest_token": integrityToken
        ]
        // APNs puede llegar después de que el usuario abrió la app. La API
        // acepta en ese intervalo una instalación App Check verificada, pero
        // no la elegirá para push hasta que este token se guarde.
        if let pushToken = apnsToken {
            registrationPayload["apns_token"] = pushToken
        }
        if let latitude, let longitude {
            registrationPayload["latitude"] = NativePrivacyAccess.coordinate(latitude)
            registrationPayload["longitude"] = NativePrivacyAccess.coordinate(longitude)
        } else {
            registrationPayload["zone_id"] = zoneId ?? "global"
        }

        request.httpBody = try JSONSerialization.data(withJSONObject: registrationPayload)

        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw SeismikAPIError.malformedResponse
        }
        guard (200...299).contains(httpResponse.statusCode) else {
            let message = String(data: data, encoding: .utf8) ?? "Registro rechazado"
            throw SeismikAPIError.rejected(status: httpResponse.statusCode, message: message)
        }

        struct RegisterResponse: Decodable {
            let device_id: String
            let registered: Bool
            let crowd_token: String
            let device_session_token: String
        }

        let decoded = try JSONDecoder().decode(RegisterResponse.self, from: data)
        guard decoded.registered,
              !decoded.crowd_token.isEmpty,
              !decoded.device_session_token.isEmpty else {
            throw SeismikAPIError.malformedResponse
        }
        try keychain.set(decoded.device_session_token, for: Self.sessionTokenKey)
        try keychain.set(decoded.crowd_token, for: Self.crowdTokenKey)
        return true
    }

    // MARK: - Eventos Sísmicos

    /// Últimos sismos confirmados sin registro ni ubicación (Always Free API). Es lo que
    /// ve quien todavía no activó las funciones personales.
    public func fetchPublicEvents() async throws -> [SeismicEvent] {
        var components = URLComponents(url: baseURL.appendingPathComponent("v1/public/showcase-events"), resolvingAgainstBaseURL: true)
        components?.queryItems = [URLQueryItem(name: "limit", value: "20")]
        guard let url = components?.url else { throw SeismikAPIError.malformedResponse }
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw SeismikAPIError.malformedResponse
        }
        return try parseAndCacheEvents(data)
    }

    /// Obtiene el historial de sismos recientes con soporte para autorización de sesión, reintento y caché offline.
    public func fetchRecentEvents(
        sources: [String] = ["usgs_global", "emsc_global"],
        days: Int = 15,
        minimumMagnitude: Double = 2.5
    ) async throws -> [SeismicEvent] {
        if !isRegistered { _ = try await registerDevice() }

        var components = URLComponents(url: baseURL.appendingPathComponent("v1/events/history"), resolvingAgainstBaseURL: true)
        components?.queryItems = [
            URLQueryItem(name: "sources", value: sources.sorted().joined(separator: ",")),
            URLQueryItem(name: "days", value: "\(days)"),
            URLQueryItem(name: "minimum_magnitude", value: String(format: "%.1f", minimumMagnitude)),
            URLQueryItem(name: "limit", value: "\(transfer.eventLimit)")
        ]

        guard let url = components?.url else {
            throw SeismikAPIError.malformedResponse
        }

        var request = URLRequest(url: url)
        if let sessionToken = deviceSessionToken {
            request.setValue(sessionToken, forHTTPHeaderField: "X-Seismik-Device-Session")
        }

        // Un fallo se informa. Devolver aquí la copia guardada hacía que la app
        // dijera «Sincronizado» con sismos de hace días; SeismikState la muestra
        // marcada como sin conexión.
        let (data, response) = try await historyTransfer(request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw SeismikAPIError.malformedResponse
        }
        // Si la sesión expiró o es inválida, refrescar registro y reintentar una vez
        if httpResponse.statusCode == 401 {
            try? keychain.remove(Self.sessionTokenKey)
            let registered = try await registerDevice()
            if registered, let freshToken = deviceSessionToken {
                request.setValue(freshToken, forHTTPHeaderField: "X-Seismik-Device-Session")
                let (retryData, retryResponse) = try await historyTransfer(request)
                if let retryHttp = retryResponse as? HTTPURLResponse, (200...299).contains(retryHttp.statusCode) {
                    return try parseAndCacheEvents(retryData)
                }
            }
        }
        guard (200...299).contains(httpResponse.statusCode) else {
            let message = String(data: data, encoding: .utf8) ?? ""
            throw SeismikAPIError.rejected(status: httpResponse.statusCode, message: message)
        }
        return try parseAndCacheEvents(data)
    }

    /// Última lista que llegó bien del servidor, para mostrar algo sin red.
    public func cachedEvents() -> [SeismicEvent] {
        loadCachedEvents()
    }

    private func historyTransfer(_ original: URLRequest) async throws -> (Data, URLResponse) {
        var request = original
        request.timeoutInterval = transfer.timeout
        request.cachePolicy = .reloadIgnoringLocalCacheData
        let started = Date()
        do {
            let result = try await session.data(for: request)
            if let http = result.1 as? HTTPURLResponse {
                if (200...299).contains(http.statusCode) {
                    transfer.succeeded(seconds: Date().timeIntervalSince(started), bytes: result.0.count)
                } else if http.statusCode >= 500 || http.statusCode == 429 { transfer.failed() }
            }
            return result
        } catch {
            if let error = error as? URLError, error.code != .cancelled { transfer.failed() }
            throw error
        }
    }

    // MARK: - Estaciones Sismológicas

    /// Obtiene el listado de estaciones sismológicas activas de la red.
    public func fetchStations() async throws -> [SeismicStation] {
        let defaults = UserDefaults.standard
        let saved = defaults.data(forKey: Self.stationsCacheKey)
        let savedAt = defaults.double(forKey: Self.stationsCacheDateKey)
        let cached = saved.flatMap { try? JSONDecoder().decode([SeismicStation].self, from: $0) } ?? []
        if lowBandwidth || (!cached.isEmpty && Date().timeIntervalSince1970 - savedAt < 43200) {
            return cached
        }
        if !isRegistered { _ = try await registerDevice() }
        let url = baseURL.appendingPathComponent("v1/network/stations")
        var request = URLRequest(url: url)
        if let sessionToken = deviceSessionToken {
            request.setValue(sessionToken, forHTTPHeaderField: "X-Seismik-Device-Session")
        }

        do {
            let (data, response) = try await session.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse else {
                throw SeismikAPIError.malformedResponse
            }
            guard (200...299).contains(httpResponse.statusCode) else {
                let message = String(data: data, encoding: .utf8) ?? ""
                throw SeismikAPIError.rejected(status: httpResponse.statusCode, message: message)
            }

            struct StationsResponse: Decodable {
                let stations: [SeismicStation]
            }

            if let decoded = try? JSONDecoder().decode(StationsResponse.self, from: data) {
                if let encoded = try? JSONEncoder().encode(decoded.stations) {
                    defaults.set(encoded, forKey: Self.stationsCacheKey)
                    defaults.set(Date().timeIntervalSince1970, forKey: Self.stationsCacheDateKey)
                }
                return decoded.stations
            }
            throw SeismikAPIError.malformedResponse
        } catch {
            if !cached.isEmpty { return cached }
            throw error
        }
    }

    // MARK: - Reportes Ciudadanos con Firma Criptográfica HMAC

    public var pendingReportCount: Int { queue.pendingCount }

    /// Envía un reporte de sismo sentido; si no hay red, lo guarda para después.
    public func submitFeltReport(_ report: FeltReportPayload) async throws -> ReportSubmission {
        guard NativePrivacyAccess.permits("voluntary_reports") else { throw SeismikAPIError.rejected(status: 403, message: "El representante no ha autorizado los reportes") }
        let body = try NativePrivacyAccess.limitedBody(encoder.encode(report))
        return try await submit(kind: .felt, reportId: report.reportId, body: body)
    }

    /// Envía un reporte de daños; si no hay red, lo guarda para después.
    public func submitDamageReport(_ report: DamageReportPayload) async throws -> ReportSubmission {
        guard NativePrivacyAccess.permits("voluntary_reports") else { throw SeismikAPIError.rejected(status: 403, message: "El representante no ha autorizado los reportes") }
        let body = try NativePrivacyAccess.limitedBody(encoder.encode(report))
        return try await submit(kind: .damage, reportId: report.reportId, body: body)
    }

    /// Reenvía los reportes que quedaron guardados sin conexión.
    @discardableResult
    public func flushPendingReports() async -> QueueFlushResult {
        guard NativePrivacyAccess.permits("voluntary_reports") else {
            return QueueFlushResult(sent: 0, remaining: queue.pendingCount, discarded: 0, lastError: "Los reportes guardados esperan autorización; no se han eliminado.")
        }
        if offlineEmergencyMode {
            return QueueFlushResult(sent: 0, remaining: queue.pendingCount, discarded: 0, lastError: nil)
        }
        return await queue.flush { [weak self] pending in
            guard let self else { return }
            _ = try await self.deliver(kind: pending.kind, body: pending.body)
        }
    }

    private func submit(
        kind: PendingReportKind,
        reportId: String,
        body: Data
    ) async throws -> ReportSubmission {
        if offlineEmergencyMode {
            queue.enqueue(PendingReport(reportId: reportId, kind: kind, body: body))
            return .queued
        }
        if !isRegistered { _ = try? await registerDevice() }
        do {
            let duplicate = try await deliver(kind: kind, body: body)
            // Aprovecha que hay red para vaciar lo que quedó de intentos previos.
            await flushPendingReports()
            return .sent(duplicate: duplicate)
        } catch let error as SeismikAPIError where error.isPermanent {
            throw error
        } catch {
            // Se guarda el cuerpo exacto: el `report_id` y la hora de
            // observación no cambian, así que el reenvío no crea un duplicado.
            queue.enqueue(PendingReport(reportId: reportId, kind: kind, body: body))
            return .queued
        }
    }

    /// Publica el cuerpo exacto en la API y devuelve si el servidor lo consideró
    /// duplicado. Lanza `SeismikAPIError.rejected` para que la cola distinga un
    /// rechazo definitivo de una caída de red.
    @discardableResult
    private func deliver(kind: PendingReportKind, body: Data) async throws -> Bool {
        guard NativePrivacyAccess.permits("voluntary_reports") else { throw URLError(.userAuthenticationRequired) }
        let body = try NativePrivacyAccess.limitedBody(body)
        let url = baseURL.appendingPathComponent(kind.path)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = body

        if let secret = crowdToken {
            let timestamp = String(format: "%.3f", Date().timeIntervalSince1970)
            request.setValue(timestamp, forHTTPHeaderField: "X-Seismik-Timestamp")
            request.setValue(
                hmacSha256Hex(secret: secret, timestamp: timestamp, body: body),
                forHTTPHeaderField: "X-Seismik-Signature"
            )
        }
        if let sessionToken = deviceSessionToken {
            request.setValue(sessionToken, forHTTPHeaderField: "X-Seismik-Device-Session")
        }

        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw SeismikAPIError.malformedResponse
        }
        guard (200...299).contains(httpResponse.statusCode) else {
            let message = String(data: data, encoding: .utf8) ?? ""
            throw SeismikAPIError.rejected(status: httpResponse.statusCode, message: message)
        }
        struct Accepted: Decodable { let duplicate: Bool? }
        return (try? JSONDecoder().decode(Accepted.self, from: data))?.duplicate ?? false
    }

    // MARK: - Alertas recibidas sin conexión

    /// Recupera del servidor las alertas emitidas mientras el teléfono no tuvo
    /// red, con el mismo cursor que usa la app de Android para no repetirlas.
    public func fetchMissedAlerts() async -> [SeismicEvent] {
        guard let sessionToken = deviceSessionToken else { return [] }
        var components = URLComponents(
            url: baseURL.appendingPathComponent("v1/alerts/recent"),
            resolvingAgainstBaseURL: true
        )
        var items = [URLQueryItem(name: "device_id", value: deviceId)]
        if let cursor = UserDefaults.standard.string(forKey: Self.alertCursorKey), !cursor.isEmpty {
            items.append(URLQueryItem(name: "since", value: cursor))
        }
        components?.queryItems = items
        guard let url = components?.url else { return [] }

        var request = URLRequest(url: url)
        request.setValue(sessionToken, forHTTPHeaderField: "X-Seismik-Device-Session")

        struct LedgerPage: Decodable {
            let alerts: [SeismicEvent]
            let cursor: String?
        }

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse,
                  (200...299).contains(http.statusCode) else {
                // Un 404 significa que el registro se perdió; el próximo alta lo
                // restablece y no hay nada que recuperar entretanto.
                return []
            }
            guard let page = try? JSONDecoder().decode(LedgerPage.self, from: data) else {
                return []
            }
            if let next = page.cursor, !next.isEmpty {
                UserDefaults.standard.set(next, forKey: Self.alertCursorKey)
            }
            return page.alerts
        } catch {
            return []
        }
    }

    // MARK: - OAuth de cuenta Seismik

    public func exchangeMobileOAuthCode(_ code: String, verifier: String) async throws -> SeismikAccount {
        var request = URLRequest(url: URL(string: "https://auth.seismik.org/v1/oauth/mobile/exchange")!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(
            withJSONObject: ["code": code, "code_verifier": verifier]
        )
        return try await storeAccountSession(from: request)
    }

    public func signInWithGoogle(idToken: String) async throws -> SeismikAccount {
        var request = URLRequest(url: URL(string: "https://auth.seismik.org/v1/oauth/mobile/google")!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: ["id_token": idToken])
        return try await storeAccountSession(from: request)
    }

    private func storeAccountSession(from request: URLRequest) async throws -> SeismikAccount {
        let (data, response) = try await session.data(for: request)
        try assertSuccess(response, data: data)
        struct Exchange: Decodable {
            let mobileSessionToken: String
            let uid: String
            let email: String
            let name: String
            enum CodingKeys: String, CodingKey {
                case mobileSessionToken = "mobile_session_token"
                case uid, email, name
            }
        }
        let result = try JSONDecoder().decode(Exchange.self, from: data)
        let account = SeismikAccount(uid: result.uid, email: result.email, name: result.name)
        try keychain.set(result.mobileSessionToken, for: Self.accountSessionKey)
        UserDefaults.standard.set(try JSONEncoder().encode(account), forKey: Self.accountProfileKey)
        return account
    }

    /// Borra la sesión local. Llama antes a `unlinkDeviceFromAccount()` para que
    /// el teléfono deje de recibir los avisos de la familia.
    public func signOutAccount() throws {
        try keychain.remove(Self.accountSessionKey)
        UserDefaults.standard.removeObject(forKey: Self.accountProfileKey)
    }

    public func revokeAccountSession() async throws {
        guard let token = accountSessionToken else { return }
        var request = URLRequest(url: URL(string: "https://auth.seismik.org/v1/oauth/mobile/logout")!)
        request.httpMethod = "POST"
        request.timeoutInterval = 5
        request.setValue(token, forHTTPHeaderField: "X-Seismik-Account-Session")
        let (data, response) = try await session.data(for: request)
        try assertSuccess(response, data: data)
    }

    /// Asocia este iPhone a la cuenta: aquí llegarán los avisos de la familia.
    public func linkDeviceToAccount() async throws {
        var request = try accountRequest(path: "v1/account/device", requireDevice: true)
        request.httpMethod = "POST"
        let (data, response) = try await sendAccountRequest(request)
        try assertSuccess(response, data: data)
    }

    /// Envía la señal de edad de Apple (Declared Age Range). Solo es un indicio para pedir la
    /// verificación con Didit. Sale únicamente si es menor o no (`under_18`): ni el rango ni la
    /// edad viajan al servidor, que tampoco los guarda.
    public func sendAgeSignal(status: String, under18: Bool?) async throws -> (ageCheckRequired: Bool, minor: Bool) {
        var request = try accountRequest(path: "v1/account/age-signal")
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        var body: [String: Any] = ["source": "apple", "status": status]
        if let under18 { body["under_18"] = under18 }
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await sendAccountRequest(request)
        try assertSuccess(response, data: data)
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        return ((json["age_check_required"] as? Bool) ?? false, (json["minor"] as? Bool) ?? false)
    }

    public func unlinkDeviceFromAccount() async throws {
        var request = try accountRequest(path: "v1/account/device", requireDevice: true)
        request.httpMethod = "DELETE"
        let (data, response) = try await sendAccountRequest(request)
        if (response as? HTTPURLResponse)?.statusCode != 204 {
            try assertSuccess(response, data: data)
        }
    }

    // MARK: - Círculos familiares voluntarios

    public func fetchFamilyCircle() async throws -> FamilyCircle? {
        var request = try accountRequest(path: "v1/family/circle")
        request.httpMethod = "GET"
        let (data, response) = try await sendAccountRequest(request)
        if let http = response as? HTTPURLResponse, http.statusCode == 404,
           String(data: data, encoding: .utf8)?.contains("No family circle found") == true {
            return nil
        }
        try assertSuccess(response, data: data)
        return try JSONDecoder().decode(FamilyCircle.self, from: data)
    }

    public func createFamilyCircle(displayName: String, circleName: String) async throws {
        _ = try await familySend(
            path: "v1/family/circle", method: "POST",
            body: ["display_name": displayName.trimmingCharacters(in: .whitespacesAndNewlines),
                   "circle_name": circleName.trimmingCharacters(in: .whitespacesAndNewlines)]
        )
    }

    public func renameFamilyCircle(_ circleName: String) async throws {
        _ = try await familySend(
            path: "v1/family/circle", method: "PUT",
            body: ["circle_name": circleName.trimmingCharacters(in: .whitespacesAndNewlines)]
        )
    }

    public func createFamilyInvitation(displayName: String) async throws -> String {
        let data = try await familySend(
            path: "v1/family/circle/invitations", method: "POST",
            body: ["display_name": displayName]
        )
        struct Invitation: Decodable {
            let inviteCode: String
            enum CodingKeys: String, CodingKey { case inviteCode = "invite_code" }
        }
        return try JSONDecoder().decode(Invitation.self, from: data).inviteCode
    }

    public func joinFamilyCircle(inviteCode: String, displayName: String) async throws {
        _ = try await familySend(
            path: "v1/family/join", method: "POST",
            body: ["invite_code": inviteCode.trimmingCharacters(in: .whitespacesAndNewlines),
                   "display_name": displayName.trimmingCharacters(in: .whitespacesAndNewlines)]
        )
    }

    public func shareFamilyLocation(
        latitude: Double, longitude: Double, minutes: Int, precise: Bool
    ) async throws {
        _ = try await familySend(
            path: "v1/family/location", method: "PUT",
            body: [
                "latitude": latitude,
                "longitude": longitude,
                "share_minutes": minutes,
                "precision": precise ? "precise" : "approximate",
                "precise_location_consent": precise,
            ]
        )
    }

    public func stopSharingFamilyLocation() async throws {
        var request = try accountRequest(path: "v1/family/location")
        request.httpMethod = "DELETE"
        let (data, response) = try await sendAccountRequest(request)
        if (response as? HTTPURLResponse)?.statusCode != 204 {
            try assertSuccess(response, data: data)
        }
    }

    public func setAutomaticFamilyLocation(_ enabled: Bool) async throws {
        _ = try await familySend(path: "v1/family/automatic-location", method: "PUT",
                                 body: ["enabled": enabled])
    }

    public func fetchFamilyMessages(senderId: String, circleId: String, recipientId: String? = nil) async throws -> [FamilyChatMessage] {
        var request = try accountRequest(path: "v1/family/messages")
        var components = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)!
        components.queryItems = [URLQueryItem(name: "sender_id", value: senderId)]
        if let recipientId { components.queryItems?.append(URLQueryItem(name: "recipient_id", value: recipientId)) }
        request.url = components.url
        request.timeoutInterval = 10
        let (data, response) = try await sendAccountRequest(request)
        try assertSuccess(response, data: data)
        struct Result: Decodable { let circle_id: String; let messages: [FamilyChatMessage] }
        let result = try JSONDecoder().decode(Result.self, from: data)
        guard result.circle_id == circleId else { throw SeismikAPIError.accountRequired }
        return result.messages
    }

    public func sendFamilyMessage(_ message: PendingFamilyMessage) async throws {
        var request = try accountRequest(path: "v1/family/messages")
        request.httpMethod = "POST"
        request.timeoutInterval = 10
        request.httpBody = try JSONEncoder().encode(message)
        let (data, response) = try await sendAccountRequest(request)
        try assertSuccess(response, data: data)
    }

    public func blockFamilyMessages(recipientId: String, blocked: Bool) async throws {
        _ = try await familySend(path: "v1/family/messages/block", method: "POST", body: ["recipient_id": recipientId, "blocked": blocked])
    }

    /// «Estoy bien» o «Necesito ayuda». Con coordenadas las comparte con la
    /// familia durante `minutes`; sin ellas el aviso sale igual.
    public func reportFamilyStatus(
        needsHelp: Bool,
        eventId: String?,
        latitude: Double?,
        longitude: Double?,
        precise: Bool,
        minutes: Int = 240
    ) async throws {
        var statusBody: [String: Any] = [
            "status": needsHelp ? "need_help" : "safe",
            "share_minutes": minutes,
        ]
        // Un identificador que el servidor rechazaría no debe impedir el aviso.
        if let eventId,
           eventId.range(of: "^[A-Za-z0-9._:-]{1,128}$", options: .regularExpression) != nil {
            statusBody["event_id"] = eventId
        }
        if let latitude, let longitude {
            let location: [String: Any] = [
                "latitude": latitude,
                "longitude": longitude,
                "precision": precise ? "precise" : "approximate",
                "precise_location_consent": precise,
            ]
            statusBody["location"] = location
        }
        _ = try await familySend(path: "v1/family/status", method: "PUT", body: statusBody)
    }

    // MARK: - Detección colaborativa

    /// Envía un ping de aceleración firmado. Devuelve si el servidor lo aceptó.
    @discardableResult
    public func sendShake(
        latitude: Double,
        longitude: Double,
        pgaG: Double,
        at moment: Date
    ) async -> Bool {
        guard NativePrivacyAccess.permits("collaborative_detection"),
              UserDefaults.standard.bool(forKey: "seismik.crowdsourcing_enabled"),
              UserDefaults.standard.string(forKey: NativePrivacyAccess.sensorVersionKey) == NativePrivacyAccess.version else { return false }
        guard let secret = crowdToken else { return false }
        let milliseconds = Int(moment.timeIntervalSince1970 * 1000)
        let payload: [String: Any] = [
            "device_id": deviceId,
            "lat": NativePrivacyAccess.coordinate(latitude),
            "lon": NativePrivacyAccess.coordinate(longitude),
            "pga": pgaG,
            "timestamp": milliseconds
        ]
        guard let body = try? JSONSerialization.data(withJSONObject: payload) else { return false }

        var request = URLRequest(url: baseURL.appendingPathComponent("v1/crowd/shake"))
        request.httpMethod = "POST"
        request.httpBody = body
        let timestamp = String(format: "%.3f", Double(milliseconds) / 1000)
        request.setValue(timestamp, forHTTPHeaderField: "X-Seismik-Timestamp")
        request.setValue(
            hmacSha256Hex(secret: secret, timestamp: timestamp, body: body),
            forHTTPHeaderField: "X-Seismik-Signature"
        )
        if let sessionToken = deviceSessionToken {
            request.setValue(sessionToken, forHTTPHeaderField: "X-Seismik-Device-Session")
        }

        guard let (_, response) = try? await session.data(for: request),
              let http = response as? HTTPURLResponse else { return false }
        return (200...299).contains(http.statusCode)
    }

    // MARK: - Auxiliares Criptográficos y de Caché

    public func syncPrivacyChoices(enabled: Bool) async throws {
        var request = try deviceRequest(path: "v1/devices/privacy")
        request.httpMethod = "POST"
        request.httpBody = try JSONSerialization.data(withJSONObject: ["version": NativePrivacyAccess.version,
            "crowdsourcing": enabled, "background": false, "source": "settings"])
        let (data, response) = try await session.data(for: request)
        try assertSuccess(response, data: data)
    }

    private func hmacSha256Hex(secret: String, timestamp: String, body: Data) -> String {
        let key = SymmetricKey(data: Data(secret.utf8))
        var message = Data(timestamp.utf8)
        message.append(contentsOf: [0x2E]) // "."
        message.append(body)
        let signature = HMAC<SHA256>.authenticationCode(for: message, using: key)
        return signature.map { String(format: "%02x", $0) }.joined()
    }

    private func deviceRequest(path: String) throws -> URLRequest {
        guard let sessionToken = deviceSessionToken, !sessionToken.isEmpty else {
            throw SeismikAPIError.rejected(status: 401, message: "El dispositivo aún se está preparando")
        }
        var request = URLRequest(url: baseURL.appendingPathComponent(path))
        request.setValue(sessionToken, forHTTPHeaderField: "X-Seismik-Device-Session")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        return request
    }

    /// Búsqueda de familiares exige cuenta. La sesión del dispositivo la
    /// acompaña cuando existe, para asociar el teléfono que recibe los avisos.
    private func accountRequest(path: String, requireDevice: Bool = false) throws -> URLRequest {
        if path.hasPrefix("v1/family"), !NativePrivacyAccess.permits("family") {
            throw SeismikAPIError.rejected(status: 403, message: "Familia necesita autorización vigente del representante")
        }
        guard let accountToken = accountSessionToken else {
            throw SeismikAPIError.accountRequired
        }
        let deviceToken = deviceSessionToken ?? ""
        if requireDevice && deviceToken.isEmpty {
            throw SeismikAPIError.rejected(status: 401, message: "El dispositivo aún se está preparando")
        }
        var request = URLRequest(url: baseURL.appendingPathComponent(path))
        request.setValue(accountToken, forHTTPHeaderField: "X-Seismik-Account-Session")
        if !deviceToken.isEmpty {
            request.setValue(deviceToken, forHTTPHeaderField: "X-Seismik-Device-Session")
        }
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        return request
    }

    @discardableResult
    private func familySend(path: String, method: String, body: [String: Any]) async throws -> Data {
        var request = try accountRequest(path: path)
        request.httpMethod = method
        request.httpBody = try NativePrivacyAccess.limitedBody(JSONSerialization.data(withJSONObject: body))
        let (data, response) = try await sendAccountRequest(request)
        try assertSuccess(response, data: data)
        return data
    }

    /// Retry once only when registration actually replaced the device token
    /// while this request was in flight. Account failures are never retried.
    private func sendAccountRequest(_ request: URLRequest) async throws -> (Data, URLResponse) {
        let result = try await session.data(for: request)
        guard let http = result.1 as? HTTPURLResponse, http.statusCode == 401 else { return result }
        let failure = SeismikAPIError.rejected(status: http.statusCode,
            message: String(data: result.0, encoding: .utf8) ?? "")
        guard failure.isDeviceSessionRejected, let fresh = deviceSessionToken,
              !fresh.isEmpty, fresh != request.value(forHTTPHeaderField: "X-Seismik-Device-Session") else { return result }
        var retry = request
        retry.setValue(fresh, forHTTPHeaderField: "X-Seismik-Device-Session")
        return try await session.data(for: retry)
    }

    private func assertSuccess(_ response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw SeismikAPIError.rejected(
                status: (response as? HTTPURLResponse)?.statusCode ?? 0,
                message: String(data: data, encoding: .utf8) ?? "El servidor rechazó la solicitud"
            )
        }
    }

    /// Marcador de una instalación sin atestación. Nunca pasa la verificación
    /// App Check del servidor; sólo sirve mientras ésta no se exige.
    static let unverifiedIntegrityMarker = "seismik-beta-ios-unverified"

    /// Obtiene un token efímero emitido por Firebase App Check y respaldado
    /// por DeviceCheck. Nunca se persiste.
    private func currentAppCheckToken() async throws -> String {
        try SeismikFirebaseRuntime.prepare()
        // Sin FirebaseApp, AppCheck.appCheck() lanza una excepción de Objective-C
        // que cierra la app. Mejor un error transitorio: el registro se reintenta.
        guard FirebaseApp.app() != nil else {
            throw SeismikAPIError.rejected(status: 503, message: "Firebase App Check aún no está disponible")
        }
        return try await withCheckedThrowingContinuation { continuation in
            AppCheck.appCheck().token(forcingRefresh: false) { token, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                guard let value = token?.token, !value.isEmpty else {
                    continuation.resume(throwing: SeismikAPIError.malformedResponse)
                    return
                }
                continuation.resume(returning: value)
            }
        }
    }

    private func parseAndCacheEvents(_ data: Data) throws -> [SeismicEvent] {
        struct EventsResponse: Decodable {
            let events: [SeismicEvent]
        }

        let events: [SeismicEvent]
        if let decoded = try? JSONDecoder().decode(EventsResponse.self, from: data) {
            events = decoded.events
        } else if let raw = try? JSONDecoder().decode([SeismicEvent].self, from: data) {
            events = raw
        } else {
            throw SeismikAPIError.malformedResponse
        }
        // Una lista vacía también es la respuesta vigente: con filtros que no
        // dejan ningún sismo no debe reaparecer la lista anterior.
        UserDefaults.standard.set(data, forKey: Self.eventCacheKey)
        UserDefaults.standard.set(Date(), forKey: "seismik.events_cached_at")
        return events
    }

    /// Historial guardado de la última sincronización correcta.
    ///
    /// Sin caché devuelve una lista vacía. Nunca datos de ejemplo: en una app de
    /// alerta sísmica, mostrar sismos inventados con el sello de una agencia
    /// oficial es peor que no mostrar nada.
    private func loadCachedEvents() -> [SeismicEvent] {
        guard let cachedData = UserDefaults.standard.data(forKey: Self.eventCacheKey) else {
            return []
        }
        struct EventsResponse: Decodable {
            let events: [SeismicEvent]
        }
        if let decoded = try? JSONDecoder().decode(EventsResponse.self, from: cachedData) {
            return decoded.events
        }
        if let raw = try? JSONDecoder().decode([SeismicEvent].self, from: cachedData) {
            return raw
        }
        return []
    }

}

