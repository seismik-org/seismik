import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants.dart';
import '../../state/mobile_settings.dart';

/// No personal-service providers are constructed until this gate completes.
/// Public catalogue access needs neither account, location nor notifications.
class PrivacyEntry extends StatefulWidget {
  const PrivacyEntry({
    required this.settings,
    required this.authorizedApp,
    this.httpClient,
    super.key,
  });
  final MobileSettings settings;
  final Widget authorizedApp;
  final http.Client? httpClient;

  @override
  State<PrivacyEntry> createState() => _PrivacyEntryState();
}

class _PrivacyEntryState extends State<PrivacyEntry> {
  late final http.Client _http = widget.httpClient ?? http.Client();
  static const version = '2026-11-26.1';
  static const storage = FlutterSecureStorage();
  bool _allowed = false;
  bool _busy = true;
  bool _informed = false;
  // Marca local: en este teléfono alguien se declaró menor. No sale del dispositivo.
  bool _declaredMinor = false;
  String? _age;
  String? _parentUrl;
  String? _credential;
  DateTime? _parentDeadline;
  String? _notice;
  List<Map<String, dynamic>> _publicEvents = [];
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    unawaited(_restore());
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    _declaredMinor = prefs.getBool('privacy.declared_minor') ?? false;
    final mode = prefs.getString('privacy.access_mode');
    if (mode == 'adult' &&
        prefs.getString('privacy.access_version') == version) {
      if (mounted) {
        setState(() {
          _allowed = true;
          _busy = false;
        });
      }
      return;
    }
    _credential = await storage.read(key: 'privacy.parental_credential');
    _parentUrl = await storage.read(key: 'privacy.guardian_url');
    if (_credential != null) {
      await _checkParent();
      return;
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _adult() async {
    if (_age != 'adult' || !_informed || _declaredMinor) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('privacy.access_mode', 'adult');
    await prefs.setString('privacy.access_version', version);
    await prefs.setString(
      'privacy.access_at',
      DateTime.now().toUtc().toIso8601String(),
    );
    // An adult self-declaration is recorded as such, not identity verification.
    await storage.delete(key: 'privacy.parental_credential');
    await storage.delete(key: 'privacy.guardian_url');
    await widget.settings.setParentalPurposes(null);
    if (mounted) setState(() => _allowed = true);
  }

  Future<void> _requestParent() async {
    if (_age != 'under_13' && _age != '13_17') return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('privacy.declared_minor', true);
    setState(() {
      _declaredMinor = true;
      _busy = true;
      _notice = null;
    });
    try {
      final response = await _http
          .post(
            Uri.parse(
              '${SeismikConstants.apiBaseUrl}/v1/privacy/parental/requests',
            ),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'age_band': _age}),
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) throw StateError('request');
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      _credential = data['child_credential'] as String;
      _parentUrl = data['guardian_url'] as String;
      await storage.write(
        key: 'privacy.parental_credential',
        value: _credential,
      );
      await storage.write(key: 'privacy.guardian_url', value: _parentUrl);
      if (mounted) {
        setState(
          () => _notice =
              'Tu representante debe abrir el enlace en su propia cuenta. Las funciones personales esperan la comprobación de Seismik.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _notice =
              'No se pudo preparar la solicitud. Inténtalo después; puedes consultar la información pública.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _checkParent() async {
    if (_credential == null) return;
    if (_parentDeadline != null && !_parentDeadline!.isAfter(DateTime.now())) {
      if (mounted) setState(() => _allowed = false);
      await widget.settings.setCrowdsourcingEnabled(false);
    }
    try {
      final response = await _http
          .get(
            Uri.parse(
              '${SeismikConstants.apiBaseUrl}/v1/privacy/parental/status',
            ),
            headers: {'X-Seismik-Parental-Authorization': _credential!},
          )
          .timeout(const Duration(seconds: 12));
      if (response.statusCode == 403 || response.statusCode == 404) {
        _timer?.cancel();
        _timer = null;
        await widget.settings.setCrowdsourcingEnabled(false);
        if (mounted) {
          setState(() {
            _allowed = false;
            _notice =
                'La autorización caducó o ya no está disponible. Solicita otra a tu representante.';
          });
        }
        return;
      }
      if (response.statusCode != 200) throw StateError('status');
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final approved =
          data['state'] == 'approved' &&
          (data['purposes'] as List).contains('basic_registration');
      final prefs = await SharedPreferences.getInstance();
      if (approved) {
        await widget.settings.setParentalPurposes(
          (data['purposes'] as List).cast<String>(),
        );
        _parentDeadline = DateTime.now().add(
          Duration(seconds: (data['expires_in_seconds'] as num).toInt()),
        );
        await prefs.setString('privacy.access_mode', 'parental');
        await prefs.setString('privacy.access_version', version);
      }
      if (mounted) {
        setState(() {
          _allowed = approved;
          _notice = approved
              ? null
              : 'Autorización: ${_stateLabel(data['state'])}. Puedes seguir consultando información pública.';
        });
      }
      if (approved) {
        _timer ??= Timer.periodic(
          const Duration(minutes: 2),
          (_) => unawaited(_checkParent()),
        );
      } else {
        _timer?.cancel();
        _timer = null;
        await widget.settings.setCrowdsourcingEnabled(false);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _notice =
              'No pudimos comprobar la autorización. No se habilitan funciones personales nuevas sin confirmarla.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _stateLabel(dynamic value) => switch (value) {
    'awaiting_guardian' => 'pendiente del representante',
    'pending_review' => 'pendiente de revisión de identidad y representación',
    'revoked' => 'retirada',
    'rejected' => 'no aprobada',
    _ => 'sin confirmar',
  };

  Future<void> _publicCatalogue() async {
    setState(() => _busy = true);
    try {
      final response = await _http
          .get(
            Uri.parse(
              '${SeismikConstants.apiBaseUrl}/v1/public/showcase-events',
            ),
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) throw StateError('catalogue');
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (mounted) {
        setState(
          () => _publicEvents = (data['events'] as List? ?? [])
              .whereType<Map<String, dynamic>>()
              .toList(),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _notice =
              'El catálogo público no está disponible ahora. Consulta las fuentes oficiales.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (widget.httpClient == null) _http.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_allowed) return widget.authorizedApp;
    return MaterialApp(
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xff264f86),
      ),
      home: Scaffold(
        appBar: AppBar(title: const Text('Seismik · Tu privacidad')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const Text(
                'Elige cómo quieres usar Seismik',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              const Text(
                'Puedes consultar información pública sin cuenta, ubicación ni sensores. Las funciones personales usan identificadores, ubicación si la permites y proveedores de Seismik para alertas, reportes y Familia. La participación con sensores es opcional y está apagada inicialmente.',
              ),
              TextButton(
                onPressed: () => launchUrl(
                  Uri.parse('https://seismik.org/terms-of-privacy/'),
                  mode: LaunchMode.externalApplication,
                ),
                child: const Text(
                  'Leer privacidad y cómo ejercer mis derechos',
                ),
              ),
              DropdownButtonFormField<String>(
                initialValue: _age,
                decoration: const InputDecoration(
                  labelText: 'Edad, sin fecha de nacimiento',
                ),
                items: [
                  if (!_declaredMinor)
                    const DropdownMenuItem(
                      value: 'adult',
                      child: Text('Tengo 18 años o más'),
                    ),
                  const DropdownMenuItem(
                    value: '13_17',
                    child: Text('Tengo entre 13 y 17 años'),
                  ),
                  DropdownMenuItem(
                    value: 'under_13',
                    child: Text('Tengo menos de 13 años'),
                  ),
                ],
                onChanged: _busy
                    ? null
                    : (value) => setState(() => _age = value),
              ),
              if (_declaredMinor)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Indicaste que eres menor en este teléfono, así que solo se ofrece la autorización de tu representante. Si te equivocaste, escríbenos desde PQRS (pqrs.seismik.org).',
                  ),
                ),
              if (_age == 'adult') ...[
                CheckboxListTile(
                  value: _informed,
                  title: const Text(
                    'He leído la información y autorizo los usos personales descritos. Declaro ser mayor de edad.',
                  ),
                  onChanged: (value) =>
                      setState(() => _informed = value ?? false),
                ),
                FilledButton(
                  onPressed: _informed && !_busy ? _adult : null,
                  child: const Text('Continuar con funciones personales'),
                ),
              ],
              if (_age == '13_17' || _age == 'under_13')
                FilledButton(
                  onPressed: _busy ? null : _requestParent,
                  child: const Text(
                    'Solicitar autorización a mi representante',
                  ),
                ),
              if (_parentUrl != null) ...[
                const SizedBox(height: 12),
                const Text(
                  'Comparte este enlace solo con tu representante. El control de su correo no basta: Seismik debe revisar su autorización.',
                ),
                OutlinedButton(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: _parentUrl!));
                    if (mounted) {
                      setState(
                        () => _notice =
                            'Enlace copiado. No publiques este enlace.',
                      );
                    }
                  },
                  child: const Text('Copiar enlace para mi representante'),
                ),
                OutlinedButton(
                  onPressed: _busy ? null : _checkParent,
                  child: const Text('Comprobar autorización'),
                ),
              ],
              if (_notice != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(_notice!, semanticsLabel: _notice),
                ),
              if (_busy) const LinearProgressIndicator(),
              const Divider(height: 32),
              OutlinedButton(
                onPressed: _busy ? null : _publicCatalogue,
                child: const Text(
                  'Consultar últimos sismos sin activar funciones personales',
                ),
              ),
              for (final event in _publicEvents)
                ListTile(
                  title: Text('${event['place'] ?? 'Reporte sísmico'}'),
                  subtitle: Text(
                    'Magnitud ${event['magnitude'] ?? '—'} · ${event['agency'] ?? ''} · ${event['origin_time'] ?? ''}',
                  ),
                ),
              const Text(
                'Beta experimental. No sustituye a las autoridades ni garantiza alertas. La infraestructura registra datos técnicos necesarios al consultar el catálogo.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
