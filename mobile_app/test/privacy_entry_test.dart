import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:seismik/presentation/screens/privacy_entry_screen.dart';
import 'package:seismik/state/mobile_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  testWidgets(
    'fresh install keeps personal providers behind an informed choice',
    (tester) async {
      final settings = MobileSettings();
      await settings.load();
      await tester.pumpWidget(
        PrivacyEntry(
          settings: settings,
          authorizedApp: const MaterialApp(home: Text('personal services')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('personal services'), findsNothing);
      expect(find.text('Elige cómo quieres usar Seismik'), findsOneWidget);
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tengo 18 años o más').last);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(
                FilledButton,
                'Continuar con funciones personales',
              ),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.text('Continuar con funciones personales'),
      );
      await tester.tap(find.text('Continuar con funciones personales'));
      await tester.pumpAndSettle();
      expect(find.text('personal services'), findsOneWidget);
      expect(settings.crowdsourcingEnabled, isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('privacy.access_mode'), 'adult');
    },
  );

  testWidgets('pending parental permission does not start personal services', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'privacy.parental_credential': 'fixture-credential',
    });
    final client = MockClient((request) async {
      expect(request.url.path, '/v1/privacy/parental/status');
      expect(
        request.headers['X-Seismik-Parental-Authorization'],
        'fixture-credential',
      );
      return http.Response(
        jsonEncode({
          'state': 'pending_review',
          'purposes': ['basic_registration'],
        }),
        200,
      );
    });
    await tester.pumpWidget(
      PrivacyEntry(
        settings: MobileSettings(),
        httpClient: client,
        authorizedApp: const MaterialApp(home: Text('personal services')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('personal services'), findsNothing);
    expect(
      find.textContaining('pendiente de revisión de identidad'),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    client.close();
  });

  testWidgets('quien se declaró menor ya no ve la opción de adulto', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'privacy.declared_minor': true});
    final settings = MobileSettings();
    await settings.load();
    await tester.pumpWidget(
      PrivacyEntry(
        settings: settings,
        authorizedApp: const MaterialApp(home: Text('personal services')),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    expect(find.text('Tengo 18 años o más'), findsNothing);
    expect(find.text('Tengo entre 13 y 17 años'), findsWidgets);
    expect(find.textContaining('Indicaste que eres menor'), findsOneWidget);
  });

  testWidgets('pedir autorización como menor deja la marca en el dispositivo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final client = MockClient((request) async => http.Response('', 500));
    final settings = MobileSettings();
    await settings.load();
    await tester.pumpWidget(
      PrivacyEntry(
        settings: settings,
        httpClient: client,
        authorizedApp: const MaterialApp(home: Text('personal services')),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tengo entre 13 y 17 años').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Solicitar autorización a mi representante'));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('privacy.declared_minor'), isTrue);
    expect(prefs.getString('privacy.access_mode'), isNull);
    expect(find.text('personal services'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    client.close();
  });

  test(
    'legacy sensor default is not upgraded into consent; real choices persist',
    () async {
      SharedPreferences.setMockInitialValues({
        'settings.crowdsourcing': true,
        'settings.background_crowdsourcing': true,
      });
      final settings = MobileSettings();
      await settings.load();
      expect(settings.crowdsourcingEnabled, isFalse);
      expect(settings.backgroundCrowdsourcingEnabled, isFalse);
      await settings.setCrowdsourcingEnabled(true);
      await settings.setBackgroundCrowdsourcingEnabled(true);
      final restored = MobileSettings();
      await restored.load();
      expect(restored.crowdsourcingEnabled, isTrue);
      expect(restored.backgroundCrowdsourcingEnabled, isTrue);
      expect(restored.privacyDecisionAt, isNotNull);
      await restored.setCrowdsourcingEnabled(false);
      expect(restored.backgroundCrowdsourcingEnabled, isFalse);
    },
  );
}
