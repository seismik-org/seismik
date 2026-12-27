import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../core/constants.dart';
import 'account_service.dart';

abstract interface class GoogleIdentity {
  Future<String?> idToken();
}

class GoogleNativeSignIn implements GoogleIdentity {
  @override
  Future<String?> idToken() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      await GoogleSignIn.instance.initialize(
        serverClientId: SeismikConstants.googleServerClientId,
        nonce: _freshNonce(),
      );
      final GoogleSignInAccount account = await GoogleSignIn.instance
          .authenticate();
      return account.authentication.idToken;
    } on GoogleSignInException catch (failure) {
      if (failure.code == GoogleSignInExceptionCode.canceled) {
        throw const SignInCancelled();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  String _freshNonce() {
    final Random random = Random.secure();
    return base64UrlEncode(
      List<int>.generate(24, (_) => random.nextInt(256)),
    );
  }
}
