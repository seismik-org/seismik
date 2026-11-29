import SwiftUI

/// Raíz de la aplicación nativa en SwiftUI de Seismik para iPhone.
public struct SeismikNativeAppRoot: View {
    @StateObject private var state = SeismikState.shared
    @ObservedObject private var privacy = NativePrivacyModel.shared
    @State private var selectedTab = 0
    @State private var showEmergency = false
    @Environment(\.scenePhase) private var scenePhase

    public init() {}

    public var body: some View {
        TabView(selection: $selectedTab) {
            MonitorView()
                .tabItem {
                    Label("Historial", systemImage: "clock.arrow.circlepath")
                }
                .tag(0)

            Group {
                if privacy.allowed {
                    FeltReportView(preselectedEvent: state.events.first, showsCloseButton: false)
                } else {
                    PersonalLockedView(title: "Sismo sentido", systemImage: "waveform.path.ecg",
                                       message: "Para contar cómo sentiste un sismo, activa las funciones personales. Así Seismik puede enviar tu reporte con una ubicación aproximada.")
                }
            }
                .tabItem {
                    Label("Sismo sentido", systemImage: "waveform.path.ecg")
                }
                .tag(1)

            Group {
                if privacy.allowed {
                    DamageReportView(preselectedEvent: state.events.first, showsCloseButton: false)
                } else {
                    PersonalLockedView(title: "Daños", systemImage: "house.fill",
                                       message: "Para reportar daños, activa las funciones personales. Tus reportes ayudan a dimensionar el impacto de un sismo.")
                }
            }
                .tabItem {
                    Label("Daños", systemImage: "house.fill")
                }
                .tag(2)

            Group {
                if privacy.allowed && NativePrivacyAccess.permits("family") {
                    FamilySafetyView(showsCloseButton: false)
                } else {
                    PersonalLockedView(title: "Familia", systemImage: "person.2.fill",
                                       message: privacy.allowed
                                           ? "Tu representante no autorizó Familia. Puede revisar los permisos en myaccount.seismik.org."
                                           : "Avisa a tu familia que estás bien después de un sismo. Para usar Familia, activa las funciones personales.")
                }
            }
                .tabItem {
                    Label("Familia", systemImage: "person.2.fill")
                }
                .tag(3)

            SettingsView(state: state, showsCloseButton: false)
                .tabItem {
                    Label("Configuración", systemImage: "slider.horizontal.3")
                }
                .tag(4)
        }
        .onOpenURL { url in
            guard url.scheme == "seismik" else { return }
            switch url.host {
            case "history", "map": selectedTab = 0
            case "felt", "sentido": selectedTab = 1
            case "damage", "danos": selectedTab = 2
            case "settings", "configuracion": selectedTab = 4
            case "family", "familia": selectedTab = 3
            default: selectedTab = 0
            }
        }
        .onChange(of: state.requestedTab) { tab in
            guard let tab else { return }
            selectedTab = tab
            state.requestedTab = nil
        }
        .onAppear {
            // A tapped family push can arrive before SwiftUI installs onChange.
            if let tab = state.requestedTab {
                selectedTab = tab
                state.requestedTab = nil
            }
        }
        .overlay {
            // The alarm and family check-in must be reachable from every tab.
            if let alertEvent = state.activeAlert {
                EmergencyAlertView(
                    event: alertEvent,
                    onDismiss: { state.dismissAlert() },
                    onReportSafe: { state.requestFamilyCheckIn(for: alertEvent) }
                )
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        .onChange(of: scenePhase) { phase in
            if phase == .background { AlertSoundPlayer.shared.stop() }
            guard phase == .active else { return }
            state.expireAlertIfNeeded()
            Task {
                await state.updateRegistration()
                await state.refreshData()
                state.syncCrowdsourcing()
            }
        }
        .task {
            while !Task.isCancelled {
                do { try await Task.sleep(nanoseconds: 15_000_000_000) }
                catch { break }
                if UIApplication.shared.applicationState == .active {
                    await state.refreshIfStale()
                }
            }
        }
        // Lo primero que ve una persona nueva: los permisos que una alerta necesita para llegar, pedidos de entrada
        // y no escondidos en Configuración.
        .task { if privacy.allowed { await state.evaluatePermissionsOnboarding() } }
        .fullScreenCover(isPresented: $state.showPermissionsOnboarding) {
            PermissionsOnboardingView(state: state)
        }
        // Sin señal el modo de emergencia se enciende solo y esta franja aparece arriba de todo, fuera del mapa;
        // con señal se apaga sola y desaparece.
        .safeAreaInset(edge: .top, spacing: 0) {
            if state.offlineEmergencyMode {
                EmergencyBanner(hasSignal: state.hasSignal) { showEmergency = true }
                    .transition(.move(edge: .top).combined(with: .opacity))
            } else if !privacy.allowed {
                PersonalAccessBanner()
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.25), value: privacy.allowed)
        .animation(.easeInOut(duration: 0.25), value: state.offlineEmergencyMode)
        .sheet(isPresented: $showEmergency) {
            OfflineEmergencyView(state: state, showsCloseButton: true)
        }
    }
}

/// Franja fija en la parte alta mientras el modo de emergencia está activo. Toda ella es el botón que abre la guía.
struct EmergencyBanner: View {
    let hasSignal: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: hasSignal ? "bolt.shield.fill" : "wifi.slash")
                    .font(.system(size: 20, weight: .semibold))
                VStack(alignment: .leading, spacing: 2) {
                    Text(hasSignal ? "Modo de emergencia activo" : "Sin señal · Modo de emergencia activo")
                        .font(.subheadline.weight(.semibold))
                    Text("Toca para abrir la guía y tus notas")
                        .font(.caption)
                        .opacity(0.9)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
            }
            .foregroundColor(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(Color.red)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(hasSignal ? "Modo de emergencia activo" : "Sin señal. Modo de emergencia activo")
        .accessibilityHint("Abre la guía de emergencia")
    }
}

/// Bienvenida con los permisos esenciales. «Activar ahora» dispara los diálogos del sistema en orden:
/// notificaciones y alertas críticas, y ubicación. «Ahora no» la cierra sin pedir nada; vuelve a aparecer en la
/// siguiente apertura mientras la persona no haya decidido, y deja de insistir en cuanto concede o niega.
struct PermissionsOnboardingView: View {
    @ObservedObject var state: SeismikState
    @State private var working = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer(minLength: 16)
            Image(systemName: "bell.badge.fill")
                .font(.system(size: 46))
                .foregroundColor(.red)
            Text("Activa lo esencial para que la alerta te llegue")
                .font(.title.bold())
            Text("Seismik avisa en segundos. Para que el aviso suene aunque el teléfono esté en silencio o con un modo de concentración, necesita estos permisos desde el principio.")
                .font(.body)
                .foregroundColor(.secondary)
            permissionRow(
                icon: "bell.and.waves.left.and.right.fill",
                title: "Notificaciones y alertas críticas",
                text: "Suenan con el teléfono en silencio y los simulacros llegan como una alerta real. iPhone te preguntará dos veces: acepta ambas."
            )
            permissionRow(
                icon: "location.fill",
                title: "Ubicación mientras usas la app",
                text: "Calcula si la sacudida fuerte te alcanza. Se comparte aproximada por defecto."
            )
            Spacer()
            Button {
                Task {
                    working = true
                    await state.requestEssentialPermissions()
                    working = false
                }
            } label: {
                Text(working ? "Solicitando…" : "Activar ahora")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.red)
                    .foregroundColor(.white)
                    .cornerRadius(14)
            }
            .disabled(working)
            Button("Ahora no") { state.finishPermissionsOnboarding() }
                .frame(maxWidth: .infinity)
                .foregroundColor(.secondary)
            Text("Si ya los negaste, puedes cambiarlos en Configuración > Alertas críticas.")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(24)
        .interactiveDismissDisabled()
    }

    private func permissionRow(icon: String, title: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 22))
                .frame(width: 30)
                .foregroundColor(.red)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(text).font(.subheadline).foregroundColor(.secondary)
            }
        }
    }
}
