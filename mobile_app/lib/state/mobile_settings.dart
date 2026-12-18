import 'dart:io';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/map_launcher.dart';
import '../services/privacy_disclosure.dart';

class MobileSettings extends ChangeNotifier {
  static const String _themeKey = 'settings.theme_mode';
  static const String _dynamicColorKey = 'settings.dynamic_color';
  static const String _crowdsourcingKey = 'settings.crowdsourcing';
  static const String backgroundCrowdsourcingKey =
      'settings.background_crowdsourcing';
  static const String _preciseLocationKey = 'settings.precise_location';
  static const String _minimumMagnitudeKey = 'settings.minimum_magnitude';
  static const String _historyDaysKey = 'settings.history_days';
  static const String _historySourcesKey = 'settings.history_sources';
  static const String _retiredSgcSource = 'sgc_colombia';
  static const String _preliminaryHistoryMigratedKey =
      'settings.preliminary_history_migrated';
  static const String _emscHistoryMigratedKey =
      'settings.emsc_history_migrated';
  static const String _earlyAlertsKey = 'settings.early_alerts';
  static const String _officialUpdatesKey = 'settings.official_updates';
  static const String _notificationMagnitudeKey =
      'settings.notification_magnitude';
  static const String _alertRadiusKey = 'settings.alert_radius_km';
  static const String _mapProviderKey = 'settings.map_provider';
  static const String _governmentNoticeSeenKey =
      'settings.government_notice_seen';

  /// Radios ofrecidos para el umbral de cercanía de las alertas.
  static const List<double> alertRadiusOptions = <double>[
    50,
    100,
    150,
    250,
    400,
    600,
  ];

  ThemeMode themeMode = ThemeMode.system;
  bool useDynamicColor = true;
  bool crowdsourcingEnabled = false;
  String? privacyDecisionAt;
  Set<String>? parentalPurposes;
  bool permits(String purpose) =>
      parentalPurposes == null || parentalPurposes!.contains(purpose);
  bool backgroundCrowdsourcingEnabled = false;
  bool preciseLocationByDefault = false;
  double minimumHistoryMagnitude = 2.5;
  int historyDays = 7;
  Set<String> historySources = <String>{
    'usgs_global',
    'emsc_global',
    'seismik_seedlink_preliminary',
  };
  bool receiveEarlyAlerts = true;
  bool receiveOfficialUpdates = true;
  double minimumNotificationMagnitude = 4.0;
  double alertRadiusKm = 250.0;
  MapProvider mapProvider = MapProvider.system;
  bool governmentNoticeSeen = false;

  Future<void> load() async {
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    parentalPurposes =
        preferences.getString('privacy.access_mode') == 'parental'
        ? (preferences.getStringList('privacy.parental_purposes') ?? <String>[])
              .toSet()
        : null;
    themeMode = switch (preferences.getString(_themeKey)) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    useDynamicColor = preferences.getBool(_dynamicColorKey) ?? true;
    // An old enabled default is not evidence of an informed decision.
    final bool currentChoice =
        preferences.getString('privacy.choice_version') == privacyChoiceVersion;
    crowdsourcingEnabled =
        currentChoice && (preferences.getBool(_crowdsourcingKey) ?? false);
    privacyDecisionAt = preferences.getString('privacy.choice_at');
    backgroundCrowdsourcingEnabled =
        currentChoice &&
        crowdsourcingEnabled &&
        (preferences.getBool(backgroundCrowdsourcingKey) ?? false);
    if (!currentChoice) {
      await preferences.setBool(_crowdsourcingKey, false);
      await preferences.setBool(backgroundCrowdsourcingKey, false);
    }
    preciseLocationByDefault =
        preferences.getBool(_preciseLocationKey) ?? false;
    minimumHistoryMagnitude =
        preferences.getDouble(_minimumMagnitudeKey) ?? 2.5;
    historyDays = preferences.getInt(_historyDaysKey) ?? 7;
    final List<String>? sources = preferences.getStringList(_historySourcesKey);
    // El SGC dejó de ser proveedor de la app; se retira de selecciones guardadas.
    final Set<String> stored = (sources ?? const <String>[])
        .where((String id) => id != _retiredSgcSource)
        .toSet();
    if (stored.isNotEmpty) {
      historySources = stored;
      // Se incorpora una sola vez a instalaciones existentes. Luego la
      // persona conserva el control: al desactivarla no reaparece al reiniciar.
      if (!(preferences.getBool(_preliminaryHistoryMigratedKey) ?? false)) {
        historySources.add('seismik_seedlink_preliminary');
        await preferences.setBool(_preliminaryHistoryMigratedKey, true);
      }
      // EMSC complementa los catálogos oficiales existentes. Se añade una sola
      // vez; tras desactivarlo, la preferencia de la persona prevalece.
      if (!(preferences.getBool(_emscHistoryMigratedKey) ?? false)) {
        historySources.add('emsc_global');
        await preferences.setBool(_emscHistoryMigratedKey, true);
      }
    }
    receiveEarlyAlerts = preferences.getBool(_earlyAlertsKey) ?? true;
    receiveOfficialUpdates = preferences.getBool(_officialUpdatesKey) ?? true;
    minimumNotificationMagnitude =
        preferences.getDouble(_notificationMagnitudeKey) ?? 4.0;
    alertRadiusKm = _normalizeRadius(preferences.getDouble(_alertRadiusKey));
    final String? savedMapProvider = preferences.getString(_mapProviderKey);
    // Apple Maps is a real native choice on a fresh iPhone installation.  It
    // must not inherit Android's generic browser/system fallback.
    mapProvider = savedMapProvider == null && Platform.isIOS
        ? MapProvider.apple
        : MapProvider.fromName(savedMapProvider);
    governmentNoticeSeen =
        preferences.getBool(_governmentNoticeSeenKey) ?? false;
  }

  /// Los umbrales fuera de rango del servidor se ajustan al valor admitido más
  /// cercano en lugar de rechazar el registro del dispositivo.
  static double _normalizeRadius(double? value) {
    if (value == null) return 250.0;
    return value.clamp(10, 2000).toDouble();
  }

  Future<void> setThemeMode(ThemeMode value) async {
    if (themeMode == value) return;
    themeMode = value;
    notifyListeners();
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setString(_themeKey, value.name);
  }

  Future<void> setUseDynamicColor(bool value) async {
    if (useDynamicColor == value) return;
    useDynamicColor = value;
    notifyListeners();
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_dynamicColorKey, value);
  }

  Future<void> setCrowdsourcingEnabled(bool value) async {
    if (value && !permits('collaborative_detection')) return;
    if (crowdsourcingEnabled == value) return;
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_crowdsourcingKey, value);
    await _recordPrivacyDecision(preferences);
    if (!value) {
      backgroundCrowdsourcingEnabled = false;
      await preferences.setBool(backgroundCrowdsourcingKey, false);
    }
    crowdsourcingEnabled = value;
    notifyListeners();
  }

  Future<void> setBackgroundCrowdsourcingEnabled(bool value) async {
    if (value && !crowdsourcingEnabled) return;
    if (backgroundCrowdsourcingEnabled == value) return;
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setBool(backgroundCrowdsourcingKey, value);
    await _recordPrivacyDecision(preferences);
    backgroundCrowdsourcingEnabled = value;
    notifyListeners();
  }

  Future<void> _recordPrivacyDecision(SharedPreferences preferences) async {
    privacyDecisionAt = DateTime.now().toUtc().toIso8601String();
    await preferences.setString('privacy.choice_version', privacyChoiceVersion);
    await preferences.setString('privacy.choice_at', privacyDecisionAt!);
  }

  /// The notification stop button changes the preference in another isolate.
  Future<void> reloadBackgroundCrowdsourcing() async {
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.reload();
    final bool value = preferences.getBool(backgroundCrowdsourcingKey) ?? false;
    if (value != backgroundCrowdsourcingEnabled) {
      backgroundCrowdsourcingEnabled = value;
      notifyListeners();
    }
  }

  Future<void> setPreciseLocationByDefault(bool value) async {
    if (value && !permits('precise_location')) return;
    if (preciseLocationByDefault == value) return;
    preciseLocationByDefault = value;
    notifyListeners();
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_preciseLocationKey, value);
  }

  Future<void> setMinimumHistoryMagnitude(double value) async {
    final double normalized = value.clamp(0, 8).toDouble();
    if (minimumHistoryMagnitude == normalized) return;
    minimumHistoryMagnitude = normalized;
    notifyListeners();
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setDouble(_minimumMagnitudeKey, normalized);
  }

  Future<void> setHistoryDays(int value) async {
    final int normalized = value.clamp(1, 30);
    if (historyDays == normalized) return;
    historyDays = normalized;
    notifyListeners();
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setInt(_historyDaysKey, normalized);
  }

  Future<void> setHistorySource(String sourceId, bool enabled) async {
    final Set<String> next = Set<String>.of(historySources);
    enabled ? next.add(sourceId) : next.remove(sourceId);
    if (next.isEmpty ||
        next.length == historySources.length &&
            next.containsAll(historySources)) {
      return;
    }
    historySources = next;
    notifyListeners();
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(
      _historySourcesKey,
      historySources.toList()..sort(),
    );
  }

  Future<void> setReceiveEarlyAlerts(bool value) async {
    if (receiveEarlyAlerts == value) return;
    receiveEarlyAlerts = value;
    notifyListeners();
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_earlyAlertsKey, value);
  }

  Future<void> setReceiveOfficialUpdates(bool value) async {
    if (receiveOfficialUpdates == value) return;
    receiveOfficialUpdates = value;
    notifyListeners();
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_officialUpdatesKey, value);
  }

  Future<void> setMinimumNotificationMagnitude(double value) async {
    final double normalized = value.clamp(0, 9).toDouble();
    if (minimumNotificationMagnitude == normalized) return;
    minimumNotificationMagnitude = normalized;
    notifyListeners();
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setDouble(
      _notificationMagnitudeKey,
      minimumNotificationMagnitude,
    );
  }

  /// Umbral de cercanía: sólo llegan avisos con epicentro dentro de este radio.
  Future<void> setAlertRadiusKm(double value) async {
    final double normalized = _normalizeRadius(value);
    if (alertRadiusKm == normalized) return;
    alertRadiusKm = normalized;
    notifyListeners();
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setDouble(_alertRadiusKey, normalized);
  }

  Future<void> setMapProvider(MapProvider value) async {
    if (mapProvider == value) return;
    mapProvider = value;
    notifyListeners();
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setString(_mapProviderKey, value.name);
  }

  /// Registra que se presentó el aviso de independencia y las fuentes.
  /// No condiciona ninguna función ni recopila datos: sólo evita repetir el
  /// cuadro de bienvenida en cada apertura.
  Future<void> acknowledgeGovernmentNotice() async {
    if (governmentNoticeSeen) return;
    governmentNoticeSeen = true;
    notifyListeners();
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_governmentNoticeSeenKey, true);
  }

  Future<void> setParentalPurposes(List<String>? values) async {
    parentalPurposes = values?.toSet();
    final prefs = await SharedPreferences.getInstance();
    if (values == null) {
      await prefs.remove('privacy.parental_purposes');
    } else {
      await prefs.setStringList('privacy.parental_purposes', values);
      if (!permits('collaborative_detection')) {
        await setCrowdsourcingEnabled(false);
      }
      if (!permits('precise_location')) {
        await setPreciseLocationByDefault(false);
      }
    }
    notifyListeners();
  }
}
