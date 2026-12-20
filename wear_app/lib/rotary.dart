import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Un único flujo de la corona para toda la app.
///
/// Cada `receiveBroadcastStream` abre su propio canal con el lado nativo, y el
/// segundo le quitaría el sitio al primero: al cerrar Familia, la lista de
/// sismos se quedaría sin corona. Con un flujo compartido, el nativo ve una
/// sola suscripción por más pantallas que escuchen.
final Stream<dynamic> rotaryEvents = const EventChannel(
  'seismik/rotary',
).receiveBroadcastStream();

class CrownHaptics {
  const CrownHaptics();

  static const MethodChannel _channel = MethodChannel('seismik/wear');

  Future<void> tick() => _play('crownTick', HapticFeedback.selectionClick);

  Future<void> limit() => _play('crownLimit', HapticFeedback.lightImpact);

  Future<void> _play(String method, Future<void> Function() fallback) async {
    try {
      await _channel.invokeMethod<void>(method);
    } on MissingPluginException {
      await fallback();
    } on PlatformException {
      await fallback();
    }
  }
}

/// Mueve `controller` con la corona mientras esta pantalla sea la de encima.
class RotaryScroll extends StatefulWidget {
  const RotaryScroll({
    required this.controller,
    required this.child,
    this.events,
    this.haptics = const CrownHaptics(),
    super.key,
  });

  final ScrollController controller;
  final Widget child;

  /// Sólo las pruebas lo cambian; en el reloj es el canal nativo.
  final Stream<dynamic>? events;

  final CrownHaptics haptics;

  @override
  State<RotaryScroll> createState() => _RotaryScrollState();
}

class _RotaryScrollState extends State<RotaryScroll> {
  static const double _tickPixels = 36;
  static const Duration _hideAfter = Duration(milliseconds: 1400);

  StreamSubscription<dynamic>? _subscription;
  Timer? _hideTimer;
  double _carried = 0;
  bool _atLimit = false;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    _subscription = (widget.events ?? rotaryEvents).listen(_onRotary);
    widget.controller.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(RotaryScroll oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onScroll);
      widget.controller.addListener(_onScroll);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onScroll);
    _hideTimer?.cancel();
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  void _reveal() {
    _hideTimer?.cancel();
    _hideTimer = Timer(_hideAfter, () {
      if (mounted) setState(() => _visible = false);
    });
    if (!_visible) setState(() => _visible = true);
  }

  void _onScroll() {
    if (!widget.controller.hasClients) return;
    _reveal();
  }

  void _onRotary(dynamic delta) {
    if (delta is! num || !widget.controller.hasClients) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    final ScrollPosition position = widget.controller.position;
    final double target = (position.pixels + delta.toDouble()).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (target == position.pixels) {
      _reveal();
      if (!_atLimit && position.maxScrollExtent > 0) {
        _atLimit = true;
        unawaited(widget.haptics.limit());
      }
      return;
    }
    _atLimit = false;
    _carried += (target - position.pixels).abs();
    widget.controller.jumpTo(target);
    if (_carried >= _tickPixels) {
      _carried %= _tickPixels;
      unawaited(widget.haptics.tick());
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color color = Theme.of(context).colorScheme.primary;
    return Stack(
      fit: StackFit.passthrough,
      children: <Widget>[
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedOpacity(
              opacity: _visible ? 1 : 0,
              duration: Duration(milliseconds: _visible ? 120 : 320),
              child: CustomPaint(
                key: const Key('indicador-corona'),
                painter: _CrownIndicatorPainter(
                  controller: widget.controller,
                  color: color,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CrownIndicatorPainter extends CustomPainter {
  _CrownIndicatorPainter({required this.controller, required this.color})
    : super(repaint: controller);

  final ScrollController controller;
  final Color color;

  static const double _sweep = math.pi / 3;
  static const double _minThumb = 0.12;

  @override
  void paint(Canvas canvas, Size size) {
    if (!controller.hasClients) return;
    final ScrollPosition position = controller.position;
    final double total =
        position.maxScrollExtent -
        position.minScrollExtent +
        position.viewportDimension;
    if (position.maxScrollExtent <= position.minScrollExtent || total <= 0) {
      return;
    }
    final double fraction = (position.viewportDimension / total).clamp(
      _minThumb,
      1.0,
    );
    final double progress =
        ((position.pixels - position.minScrollExtent) /
                (position.maxScrollExtent - position.minScrollExtent))
            .clamp(0.0, 1.0);
    const double stroke = 4;
    final double radius = math.min(size.width, size.height) / 2 - stroke - 1;
    final Rect rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: radius,
    );
    final double start = -_sweep / 2;
    final Paint track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke
      ..color = color.withValues(alpha: 0.25);
    canvas.drawArc(rect, start, _sweep, false, track);
    final double thumbSweep = _sweep * fraction;
    final double thumbStart = start + (_sweep - thumbSweep) * progress;
    final Paint thumb = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke
      ..color = color;
    canvas.drawArc(rect, thumbStart, thumbSweep, false, thumb);
  }

  @override
  bool shouldRepaint(_CrownIndicatorPainter old) =>
      old.color != color || old.controller != controller;
}
