import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../core/constants.dart';
import 'account_service.dart';

abstract interface class GoogleIdentity {
  Future<String?> idToken();
}

class GoogleNativeSignIn implements GoogleIdentity {
  Future<void>? _ready;

  @override
  Future<String?> idToken() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      await (_ready ??= GoogleSignIn.instance.initialize(
        serverClientId: SeismikConstants.googleServerClientId,
      ));
      final GoogleSignInAccount account = await GoogleSignIn.instance
          .authenticate();
      return account.authentication.idToken;
    } on GoogleSignInException catch (failure) {
      if (failure.code == GoogleSignInExceptionCode.canceled) {
        throw const SignInCancelled();
      }
      return null;
    } catch (_) {
      _ready = null;
      return null;
    }
  }
}
