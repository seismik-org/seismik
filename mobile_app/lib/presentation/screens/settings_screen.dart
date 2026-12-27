import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';

import '../../services/map_launcher.dart';
import '../../services/privacy_disclosure.dart';
import '../../services/app_links.dart';
import '../../services/background_motion_service.dart';
import '../../state/mobile_settings.dart';
import '../../state/seismik_state.dart';
import 'government_sources_screen.dart';
import 'offline_emergency_screen.dart';
import '../widgets/busy.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({required this.dynamicColorAvailable, super.key});

  final bool dynamicColorAvailable;

  static const Map<String, String> _historySources = <String, String>{
    'seismik_seedlink_preliminary': 'Seismik / SeedLink · Preliminar',
    'usgs_global': 'USGS · Global',
    'emsc_global': 'EMSC · Europa y Mediterráneo',
    'igp_peru': 'IGP · Perú',
    'ingv_italy': 'INGV · Italia',
    'geonet_new_zealand': 'GeoNet · Nueva Zelanda',
    'bmkg_indonesia': 'BMKG · Indonesia',
    'jma_japan': 'JMA · Japón',
  };

  @override
  Widget build(BuildContext context) {
    final MobileSettings settings = context.watch<MobileSettings>();
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Configuración')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: <Widget>[
          const _Header(),
          const SizedBox(height: 12),
          Consumer<SeismikState>(
            builder: (context, state, _) => ListTile(
              leading: const Icon(Icons.health_and_safety_outlined),
              title: const Text('Estado de conexión y alertas'),
              subtitle: Text(
                '${state.connectionLabel}\n'
                '${state.alertRegistrationReady ? "Dispositivo registrado" : "Registro para alertas pendiente"}\n'
                '${state.registrationMessage == null ? "" : "${state.registrationMessage}\n"}'
                'El registro no sustituye los permisos del sistema. La prueba local no comprueba la entrega remota.',
              ),
              isThreeLine: true,
              trailing: Busy(
                builder: (context, busy, run) => IconButton(
                  tooltip: 'Reintentar registro de alertas',
                  icon: busy ? const Spinner() : const Icon(Icons.refresh),
                  onPressed: busy
                      ? null
                      : () => run(state.retryAlertRegistration),
                ),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.offline_bolt_outlined),
            title: const Text('Modo de emergencia sin conexión'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const OfflineEmergencyScreen(),
              ),
            ),
          ),
          _Section(
            title: 'Alertas críticas',
            icon: Icons.notification_important_outlined,
            children: <Widget>[
              ListTile(
                leading: const Icon(Icons.fullscreen_rounded),
                title: const Text('Autorizar pantalla completa'),
                subtitle: const Text(
                  'Necesario en Android 14+ para abrir la guía con la pantalla bloqueada o apagada. Desbloqueado, Android puede mostrar un banner.',
                ),
                trailing: const Icon(Icons.open_in_new_rounded),
                onTap: () async {
                  final bool granted = await context
                      .read<SeismikState>()
                      .notifications
                      .requestCriticalAlertAccess();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          granted
                              ? 'Pantalla completa autorizada.'
                              : 'Activa “Permitir alertas a pantalla completa” para Seismik.',
                        ),
                      ),
                    );
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.crisis_alert_rounded),
                title: const Text('Probar alerta en este teléfono'),
                subtitle: const Text(
                  'Ejecuta una simulación local. No reporta un sismo ni avisa a otros usuarios.',
                ),
                trailing: const Icon(Icons.play_arrow_rounded),
                onTap: () => unawaited(
                  context
                      .read<SeismikState>()
                      .notifications
                      .runCriticalAlertTest(),
                ),
              ),
              SwitchListTile.adaptive(
                value: settings.receiveEarlyAlerts,
                onChanged: (value) =>
                    unawaited(settings.setReceiveEarlyAlerts(value)),
                title: const Text('Alertas tempranas'),
                subtitle: const Text(
                  'Suenan antes de que llegue la sacudida si se espera al menos '
                  'sacudida ligera (intensidad IV) donde estás.',
                ),
              ),
              SwitchListTile.adaptive(
                value: settings.receiveOfficialUpdates,
                onChanged: (value) =>
                    unawaited(settings.setReceiveOfficialUpdates(value)),
                title: const Text('Actualizaciones oficiales'),
                subtitle: const Text(
                  'Aviso cuando una entidad geológica confirma un sismo que se '
                  'sintió donde estás (intensidad III o más).',
                ),
              ),
              const ListTile(
                leading: Icon(Icons.track_changes_rounded),
                title: Text('Perímetro de sacudida'),
                subtitle: Text(
                  'Seismik estima con qué fuerza llega cada sismo a tu ubicación, '
                  'según su magnitud, profundidad y distancia. Si se espera '
                  'sacudida fuerte (intensidad VI o más), la alarma suena siempre, '
                  'aunque hayas apagado los avisos.',
                ),
                isThreeLine: true,
              ),
              _AlertRadiusSelector(settings: settings),
            ],
          ),
          const SizedBox(height: 12),
          _Section(
            title: 'Mapas y sincronización',
            icon: Icons.map_outlined,
            children: <Widget>[
              ListTile(
                title: const Text('Abrir epicentros con'),
                subtitle: const Text(
                  'Se usa al tocar «Abrir epicentro» en un sismo. Si la app '
                  'elegida no está instalada, se abre la versión web.',
                ),
                trailing: DropdownButton<MapProvider>(
                  value: settings.mapProvider,
                  onChanged: (value) => unawaited(
                    settings.setMapProvider(value ?? MapProvider.system),
                  ),
                  items: MapProvider.values
                      .where(
                        (provider) =>
                            provider != MapProvider.apple ||
                            Platform.isIOS ||
                            Platform.isMacOS,
                      )
                      .map(
                        (provider) => DropdownMenuItem<MapProvider>(
                          value: provider,
                          child: Text(provider.label),
                        ),
                      )
                      .toList(growable: false),
                ),
              ),
              const _PendingReportsTile(),
            ],
          ),
          const SizedBox(height: 12),
          _Section(
            title: 'Apariencia',
            icon: Icons.palette_outlined,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: SegmentedButton<ThemeMode>(
                  segments: const <ButtonSegment<ThemeMode>>[
                    ButtonSegment(
                      value: ThemeMode.system,
                      icon: Icon(Icons.settings_brightness),
                      label: Text('Sistema'),
                    ),
                    ButtonSegment(
                      value: ThemeMode.light,
                      icon: Icon(Icons.light_mode_outlined),
                      label: Text('Claro'),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      icon: Icon(Icons.dark_mode_outlined),
                      label: Text('Oscuro'),
                    ),
                  ],
                  selected: <ThemeMode>{settings.themeMode},
                  onSelectionChanged: (selection) =>
                      unawaited(settings.setThemeMode(selection.single)),
                ),
              ),
              SwitchListTile.adaptive(
                value: settings.useDynamicColor,
                onChanged: dynamicColorAvailable
                    ? (value) => unawaited(settings.setUseDynamicColor(value))
                    : null,
                title: const Text('Usa el color del sistema'),
                subtitle: Text(
                  dynamicColorAvailable
                      ? 'Usa los colores que elegiste para tu celular.'
                      : 'Tu celular no admite los colores del sistema.',
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: Wrap(
                  spacing: 8,
                  children:
                      <Color>[
                            colors.primary,
                            colors.secondary,
                            colors.tertiary,
                            colors.surfaceContainerHighest,
                          ]
                          .map(
                            (color) => Tooltip(
                              message: _hex(color),
                              child: CircleAvatar(
                                backgroundColor: color,
                                radius: 16,
                              ),
                            ),
                          )
                          .toList(growable: false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Section(
            title: 'Estado del dispositivo',
            icon: Icons.science_outlined,
            children: <Widget>[
              FutureBuilder<String>(
                future: context.read<SeismikState>().api.ensureDeviceId(),
                builder: (context, snapshot) => ListTile(
                  title: const Text('Identificador de este dispositivo'),
                  subtitle: Text(snapshot.data ?? 'Preparando…'),
                  trailing: snapshot.hasData
                      ? IconButton(
                          tooltip: 'Copiar identificador',
                          icon: const Icon(Icons.copy_rounded),
                          onPressed: () async {
                            await Clipboard.setData(
                              ClipboardData(text: snapshot.data!),
                            );
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Identificador copiado'),
                                ),
                              );
                            }
                          },
                        )
                      : null,
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: Text(
                  'Identificador usado para registrar las alertas y atender solicitudes de soporte. Compártelo sólo con soporte.',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Section(
            title: 'Fuentes y entidad pública',
            icon: Icons.account_balance_outlined,
            children: <Widget>[
              ListTile(
                leading: const Icon(Icons.open_in_new_rounded),
                title: const Text('Fuentes oficiales y aviso legal'),
                subtitle: const Text(
                  'Seismik es independiente; consulta aquí las fuentes originales de los reportes.',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const GovernmentSourcesScreen(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Section(
            title: 'Historial sísmico',
            icon: Icons.public_rounded,
            children: <Widget>[
              _MagnitudeSlider(settings: settings),
              ListTile(
                title: const Text('Periodo del historial'),
                trailing: DropdownButton<int>(
                  value: settings.historyDays,
                  items: const <DropdownMenuItem<int>>[
                    DropdownMenuItem(value: 1, child: Text('24 horas')),
                    DropdownMenuItem(value: 7, child: Text('7 días')),
                    DropdownMenuItem(value: 14, child: Text('14 días')),
                    DropdownMenuItem(value: 30, child: Text('30 días')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      unawaited(settings.setHistoryDays(value));
                    }
                  },
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Text(
                  'Fuentes del historial',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              for (final MapEntry<String, String> source
                  in _historySources.entries)
                CheckboxListTile(
                  dense: true,
                  value: settings.historySources.contains(source.key),
                  title: Text(source.value),
                  subtitle: switch (source.key) {
                    'usgs_global' => const Text(
                      'Cobertura mundial de respaldo',
                    ),
                    'emsc_global' => const Text(
                      'Centro Sismológico Euro-Mediterráneo. Fuente secundaria con atribución EMSC/CSEM.',
                    ),
                    'seismik_seedlink_preliminary' => const Text(
                      'Detección automática STA/LTA multiestación. No es un reporte oficial ni asigna magnitud sin cálculo confiable.',
                    ),
                    _ => null,
                  },
                  onChanged: (selected) => unawaited(
                    settings.setHistorySource(source.key, selected ?? false),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          _Section(
            title: 'Privacidad y sensores',
            icon: Icons.shield_outlined,
            children: <Widget>[
              Busy(
                builder: (context, busy, run) => SwitchListTile.adaptive(
                  secondary: busy ? const Spinner() : null,
                  value: settings.crowdsourcingEnabled,
                  onChanged: busy
                      ? null
                      : (value) async {
                          if (value &&
                              !await confirmCollaborativeParticipation(
                                context,
                              )) {
                            return;
                          }
                          await run(
                            () => settings.setCrowdsourcingEnabled(value),
                          );
                        },
                  title: const Text('Detección colaborativa'),
                  subtitle: const Text(
                    'Voluntaria. Requiere autorización; puedes retirarla aquí sin desactivar las alertas.',
                  ),
                ),
              ),
              if (Platform.isAndroid) ...[
                Busy(
                  builder: (context, busy, run) => SwitchListTile.adaptive(
                    secondary: busy ? const Spinner() : null,
                    value: settings.backgroundCrowdsourcingEnabled,
                    title: const Text('Sensor en segundo plano'),
                    subtitle: const Text(
                      'Voluntario, con notificación permanente y botón Detener. Consume batería; no sustituye las estaciones.',
                    ),
                    onChanged: settings.crowdsourcingEnabled && !busy
                        ? (value) async {
                            if (value) {
                              final accepted = await showDialog<bool>(
                                context: context,
                                builder: (context) => AlertDialog(
                                  title: const Text('Colaborar con Seismik'),
                                  content: const Text(
                                    'Seismik leerá el acelerómetro incluso con la pantalla apagada. Solo enviará resúmenes de sacudidas candidatas, su hora, ubicación y el identificador del dispositivo a nuestra API; no transmite las lecturas crudas continuamente. Puede consumir batería y datos. Una sacudida aislada no genera una alerta pública. Puedes detenerlo aquí o desde la notificación. Después de reiniciar o forzar el cierre, abre Seismik para reactivarlo.',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(context, false),
                                      child: const Text('Cancelar'),
                                    ),
                                    FilledButton(
                                      onPressed: () =>
                                          Navigator.pop(context, true),
                                      child: const Text('Activar'),
                                    ),
                                  ],
                                ),
                              );
                              if (accepted != true) return;
                            }
                            await run(
                              () => settings.setBackgroundCrowdsourcingEnabled(
                                value,
                              ),
                            );
                          }
                        : null,
                  ),
                ),
                ValueListenableBuilder<String>(
                  valueListenable: BackgroundMotionService.status,
                  builder: (context, status, _) => ListTile(
                    leading: const Icon(Icons.sensors),
                    title: const Text('Estado del sensor de segundo plano'),
                    subtitle: Text(status),
                  ),
                ),
              ],
              SwitchListTile.adaptive(
                value: settings.preciseLocationByDefault,
                onChanged: (value) =>
                    unawaited(settings.setPreciseLocationByDefault(value)),
                title: const Text('Ubicación precisa en reportes'),
                subtitle: const Text(
                  'Desactivada por defecto: se conserva una ubicación aproximada.',
                ),
              ),
              ListTile(
                leading: const Icon(Icons.admin_panel_settings_outlined),
                title: const Text('Permisos del sistema'),
                subtitle: const Text('Ubicación, sensores y notificaciones'),
                trailing: const Icon(Icons.open_in_new_rounded),
                onTap: Geolocator.openAppSettings,
              ),
            ],
          ),
          const SizedBox(height: 16),
          _Section(
            title: 'Información y cuenta',
            icon: Icons.info_outline_rounded,
            children: <Widget>[
              for (final link in <(String, String)>[
                ('Términos del servicio', AppLinks.terms),
                ('Privacidad', AppLinks.privacy),
                ('Código fuente y licencia', AppLinks.source),
                ('Eliminar mi cuenta', AppLinks.deleteAccount),
                ('Peticiones, quejas y reclamos (PQRS)', AppLinks.pqrs),
              ])
                ListTile(
                  title: Text(link.$1),
                  trailing: const Icon(Icons.open_in_new_rounded),
                  onTap: () => unawaited(AppLinks.open(context, link.$2)),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Los cambios quedan guardados en el teléfono y se aplican inmediatamente. '
            'Seismik es independiente y no sustituye a las autoridades ni a los servicios de emergencia.',
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  static String _hex(Color color) =>
      '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: <Widget>[
          Image.asset('assets/images/seismik_logo.png', width: 58, height: 58),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Seismik',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
                ),
                Text('Información sísmica y conexión familiar'),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.icon,
    required this.children,
  });
  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ListTile(
          leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
          title: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
        ),
        ...children,
      ],
    ),
  );
}

class _MagnitudeSlider extends StatefulWidget {
  const _MagnitudeSlider({required this.settings});
  final MobileSettings settings;

  @override
  State<_MagnitudeSlider> createState() => _MagnitudeSliderState();
}

class _MagnitudeSliderState extends State<_MagnitudeSlider> {
  late double _value = widget.settings.minimumHistoryMagnitude;

  @override
  void didUpdateWidget(covariant _MagnitudeSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settings.minimumHistoryMagnitude !=
        widget.settings.minimumHistoryMagnitude) {
      _value = widget.settings.minimumHistoryMagnitude;
    }
  }

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text('Magnitud mínima: M ${_value.toStringAsFixed(1)}'),
    subtitle: Slider(
      value: _value,
      min: 0,
      max: 7,
      divisions: 14,
      label: _value.toStringAsFixed(1),
      onChanged: (value) => setState(() => _value = value),
      onChangeEnd: (value) =>
          unawaited(widget.settings.setMinimumHistoryMagnitude(value)),
    ),
  );
}

/// Radio de respaldo: sólo decide cuando un sismo aún no tiene magnitud y, por
/// tanto, tampoco perímetro de sacudida.
class _AlertRadiusSelector extends StatelessWidget {
  const _AlertRadiusSelector({required this.settings});

  final MobileSettings settings;

  @override
  Widget build(BuildContext context) => ListTile(
    title: const Text('Radio para detecciones sin magnitud'),
    subtitle: Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Una detección preliminar sin magnitud todavía no tiene perímetro: '
            'mientras tanto se avisa dentro de este radio.',
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: MobileSettings.alertRadiusOptions
                .map(
                  (radius) => ChoiceChip(
                    label: Text('${radius.toStringAsFixed(0)} km'),
                    selected: settings.alertRadiusKm == radius,
                    onSelected: (selected) {
                      if (selected) {
                        unawaited(settings.setAlertRadiusKm(radius));
                      }
                    },
                  ),
                )
                .toList(growable: false),
          ),
        ],
      ),
    ),
    isThreeLine: true,
  );
}

/// Estado de la cola de reportes creados sin conexión.
class _PendingReportsTile extends StatelessWidget {
  const _PendingReportsTile();

  @override
  Widget build(BuildContext context) {
    final SeismikState state = context.watch<SeismikState>();
    final int pending = state.pendingReportCount;
    return ListTile(
      leading: Icon(
        pending > 0 ? Icons.cloud_upload_outlined : Icons.cloud_done_outlined,
      ),
      title: const Text('Reportes sin enviar'),
      subtitle: Text(
        pending == 0
            ? state.syncMessage ?? 'No hay reportes pendientes.'
            : (pending == 1
                  ? '1 reporte guardado se enviará al recuperar la conexión.'
                  : '$pending reportes guardados se enviarán al recuperar la conexión.'),
      ),
      trailing: pending == 0
          ? null
          : Busy(
              builder: (context, busy, run) => TextButton(
                onPressed: busy ? null : () => run(state.flushPendingReports),
                child: busy ? const Spinner() : const Text('Enviar ahora'),
              ),
            ),
    );
  }
}
