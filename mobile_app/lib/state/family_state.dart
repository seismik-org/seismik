import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/models/family_circle.dart';
import '../data/models/seismic_event.dart';
import '../data/models/seismik_account.dart';
import '../services/account_service.dart';
import '../services/api_client.dart';
import '../services/family_nickname_store.dart';
import '../services/family_messages.dart';
import '../services/google_native_sign_in.dart';
import '../services/notification_service.dart';
import 'seismik_state.dart';

/// Cuenta y círculo familiar de la persona.
///
/// Tras un sismo cada integrante avisa si está bien o necesita ayuda. Ese aviso
/// comparte su ubicación con la familia durante unas horas y les llega como
/// notificación. Sin cuenta no hay forma de saber quién es quién.
class FamilyState extends ChangeNotifier {
  FamilyState({
    required this.seismik,
    OAuthAuthorizer? authorizer,
    GoogleIdentity? google,
  }) : _authorizer = authorizer ?? OAuthBrowserFlow(),
       _google = google ?? (authorizer == null ? GoogleNativeSignIn() : null) {
    seismik.registrations.addListener(_onDeviceRegistered);
    _notifications = seismik.notifications.familyUpdates.listen(
      _onFamilyNotification,
    );
  }

  final SeismikState seismik;
  final OAuthAuthorizer _authorizer;
  final GoogleIdentity? _google;
  StreamSubscription<FamilyNotification>? _notifications;
  bool _disposed = false;

  SeismikAccount? account;
  FamilyCircle? circle;
  bool loading = false;
  bool restoring = false;
  bool circleChecked = false;
  bool signingIn = false;
  bool reporting = false;
  String? error;
  final FamilyNicknameStore _nicknameStore = const FamilyNicknameStore();
  Map<String, String> _nicknames = <String, String>{};

  String nameFor(FamilyMember member) =>
      _nicknames[member.memberId] ?? member.displayName;

  String nicknameFor(FamilyMember member) => _nicknames[member.memberId] ?? '';

  Future<void> setNickname(FamilyMember member, String value) async {
    final uid = account?.uid;
    final circleId = circle?.circleId;
    if (uid == null || circleId == null) return;
    final name = value.trim();
    if (name.runes.length > 40) {
      throw ArgumentError('Usa como máximo 40 caracteres.');
    }
    final updated = Map<String, String>.of(_nicknames);
    if (name.isEmpty) {
      updated.remove(member.memberId);
    } else {
      updated[member.memberId] = name;
    }
    await _nicknameStore.save(uid, circleId, updated);
    if (account?.uid != uid || circle?.circleId != circleId) return;
    _nicknames = updated;
    _notify();
  }

  /// Sismo tras el cual la persona pidió avisar a su familia desde la alerta.
  SeismicEvent? checkInEvent;

  /// Aumenta cuando hay que mostrar la pestaña Familia: se tocó un aviso
  /// familiar o «Avisar a mi familia» en la alerta.
  final ValueNotifier<int> openRequests = ValueNotifier<int>(0);

  ApiClient get _api => seismik.api;

  Future<void> initialize() async {
    if (!seismik.settings.permits('family')) return;
    restoring = true;
    _notify();
    try {
      account = await _api.currentAccount();
    } catch (_) {
      account = null;
    }
    restoring = false;
    _notify();
    if (account == null) return;
    await _linkDeviceQuietly();
    await refresh();
  }

  Future<void> signIn({String provider = 'google'}) async {
    if (!seismik.settings.permits('family')) {
      error =
          'Tu representante no autorizó Familia. Puede revisar los permisos en Mi cuenta.';
      _notify();
      return;
    }
    if (signingIn) return;
    signingIn = true;
    error = null;
    _notify();
    try {
      account =
          await _signInNatively(provider) ?? await _signInWithBrowser(provider);
      signingIn = false;
      _notify();
      // Se enlaza antes de leer el círculo: así el que este teléfono tenía
      // antes de exigir cuenta ya aparece como el de la persona.
      await _linkDeviceQuietly();
      await refresh();
    } on SignInCancelled {
      // Cerrar la ventana de inicio de sesión no es un error que mostrar.
    } catch (_) {
      error =
          'No se pudo iniciar sesión. Revisa tu conexión e inténtalo de nuevo.';
    } finally {
      signingIn = false;
      _notify();
    }
  }

  Future<SeismikAccount?> _signInNatively(String provider) async {
    final GoogleIdentity? google = _google;
    if (provider != 'google' || google == null) return null;
    final String? idToken = await google.idToken();
    if (idToken == null) return null;
    try {
      return await _api.signInWithGoogleIdToken(idToken);
    } on SeismikApiException {
      return null;
    }
  }

  Future<SeismikAccount> _signInWithBrowser(String provider) async {
    final PkcePair pkce = PkcePair.generate();
    final Uri callback = await _authorizer.authorize(
      provider: provider,
      challenge: pkce.challenge,
    );
    final String code = callback.queryParameters['code'] ?? '';
    if (code.isEmpty) throw const SignInCancelled();
    return _api.exchangeOAuthCode(code: code, verifier: pkce.verifier);
  }

  Future<void> signOut() async {
    try {
      // Sin esto el teléfono seguiría recibiendo los avisos de la familia.
      await _api.unlinkDeviceFromAccount();
    } catch (_) {
      // Cerrar sesión funciona también sin red.
    }
    await _api.clearAccount();
    account = null;
    circle = null;
    circleChecked = false;
    _nicknames = <String, String>{};
    checkInEvent = null;
    error = null;
    _notify();
  }

  Future<void> refresh() async {
    if (account == null) return;
    loading = true;
    _notify();
    try {
      final uid = account!.uid;
      final nextCircle = await _api.fetchFamilyCircle();
      if (nextCircle == null) {
        final saved = circle ?? await FamilyCircleCache.load(uid);
        if (account?.uid != uid) return;
        if (saved != null) {
          final savedNames = await _nicknameStore.load(uid, saved.circleId);
          if (account?.uid != uid) return;
          circle = saved;
          _nicknames = savedNames;
          error =
              'El servicio no encuentra tu círculo guardado. Conservamos su lista en este teléfono, sin confirmar el estado actual. No crees otro círculo; vuelve a intentar la consulta más tarde.';
          return;
        }
      }
      final names = nextCircle == null
          ? <String, String>{}
          : await _nicknameStore.load(uid, nextCircle.circleId);
      if (account?.uid != uid) return;
      circle = nextCircle;
      _nicknames = names;
      if (nextCircle != null) {
        try {
          await FamilyCircleCache.save(uid, nextCircle);
        } catch (_) {
          /* Online family still works. */
        }
      }
      error = null;
    } on SeismikApiException catch (failure) {
      if (failure.isAccountSessionRejected) {
        await _expireSession();
      } else {
        await _loadSavedCircle();
        error = await seismik.describeFailure(failure);
      }
    } catch (failure) {
      await _loadSavedCircle();
      error = await seismik.describeFailure(failure);
    } finally {
      loading = false;
      circleChecked = true;
      _notify();
    }
  }

  Future<void> _loadSavedCircle() async {
    final uid = account?.uid;
    if (circle != null || uid == null) return;
    try {
      final saved = await FamilyCircleCache.load(uid);
      if (account?.uid == uid) circle = saved;
    } catch (_) {
      /* Keep the existing connection error. */
    }
  }

  Future<void> createCircle({
    required String displayName,
    required String circleName,
  }) async {
    await _api.createFamilyCircle(
      displayName: displayName,
      circleName: circleName,
    );
    await refresh();
  }

  Future<void> joinCircle({
    required String inviteCode,
    required String displayName,
  }) async {
    await _api.joinFamilyCircle(
      inviteCode: inviteCode,
      displayName: displayName,
    );
    await refresh();
  }

  Future<void> renameCircle(String circleName) async {
    await _api.renameFamilyCircle(circleName);
    await refresh();
  }

  Future<String> createInvitation(String displayName) =>
      _api.createFamilyInvitation(displayName);

  Future<void> stopSharingLocation() async {
    await _api.stopSharingFamilyLocation();
    await refresh();
  }

  Future<void> setAutomaticLocationSharing(bool enabled) async {
    await _api.setAutomaticFamilyLocation(enabled);
    await refresh();
  }

  /// «Estoy bien» o «Necesito ayuda». Devuelve si se pudo incluir la ubicación.
  Future<bool> reportStatus({
    required bool needsHelp,
    bool precise = false,
    String? message,
  }) async {
    reporting = true;
    _notify();
    try {
      // Tras un sismo no se espera indefinidamente al GPS: si tarda, vale la
      // última ubicación conocida, y sin ninguna el aviso sale igual.
      final ({double latitude, double longitude})? coordinates = await seismik
          .currentCoordinates()
          .timeout(
            const Duration(seconds: 8),
            onTimeout: _lastKnownCoordinates,
          );
      await _api.reportFamilyStatus(
        needsHelp: needsHelp,
        message: message,
        eventId: checkInEvent?.id,
        latitude: coordinates?.latitude,
        longitude: coordinates?.longitude,
        precise: precise,
      );
      checkInEvent = null;
      unawaited(refresh());
      return coordinates != null;
    } on SeismikApiException catch (failure) {
      if (failure.isAccountSessionRejected) await _expireSession();
      rethrow;
    } finally {
      reporting = false;
      _notify();
    }
  }

  /// La persona tocó «Avisar a mi familia» en la alerta de un sismo.
  void requestCheckIn(SeismicEvent event) {
    checkInEvent = event;
    _notify();
    openRequests.value++;
  }

  void dismissCheckIn() {
    checkInEvent = null;
    _notify();
  }

  ({double latitude, double longitude})? _lastKnownCoordinates() {
    final position = seismik.position;
    return position == null
        ? null
        : (latitude: position.latitude, longitude: position.longitude);
  }

  void _onDeviceRegistered() {
    // Cada registro puede traer un token push nuevo: la cuenta debe apuntar a
    // este teléfono para que le lleguen los avisos de la familia.
    if (account != null) unawaited(_linkDeviceQuietly());
  }

  Future<void> _linkDeviceQuietly() async {
    try {
      await _api.linkDeviceToAccount();
    } on SeismikApiException catch (failure) {
      // Justo después de un registro la sesión del teléfono acaba de rotar y
      // el servidor responde 401 a la anterior. Eso no invalida la cuenta:
      // el enlace se repite con la sesión nueva.
      if (failure.isAccountSessionRejected) await _expireSession();
    } catch (_) {
      // Sin registro todavía; se reintenta cuando el teléfono se registre.
    }
  }

  /// Chat que debe abrirse tras tocar un aviso de mensaje: `null` = nada,
  /// `''` = chat del grupo, otro valor = identificador del familiar.
  String? pendingChat;

  void _onFamilyNotification(FamilyNotification notice) {
    if (notice.opened && notice.isMessage) {
      pendingChat = notice.privateChat ? (notice.senderId ?? '') : '';
    }
    if (notice.opened) openRequests.value++;
    unawaited(refresh());
  }

  Future<void> _expireSession() async {
    await _api.clearAccount();
    account = null;
    circle = null;
    circleChecked = false;
    _nicknames = <String, String>{};
    error = 'Tu sesión venció. Inicia sesión de nuevo para ver a tu familia.';
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    seismik.registrations.removeListener(_onDeviceRegistered);
    unawaited(_notifications?.cancel());
    openRequests.dispose();
    _authorizer.dispose();
    super.dispose();
  }
}
