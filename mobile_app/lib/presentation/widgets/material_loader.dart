import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/platform.dart';

/// Indicador circular indeterminado estilo Material Design: un arco de
/// extremos redondeados que se alarga y se acorta mientras gira.
///
/// La cabeza y la cola del arco avanzan con curvas distintas (cola retrasada),
/// de modo que el trazo se expande y se contrae; el conjunto gira con una
/// rotación continua más un desfase por ciclo, igual que el indicador de
/// conexión de Proton VPN y el de Material 3.
class MaterialLoader extends StatefulWidget {
  const MaterialLoader({
    this.size = 40,
    this.strokeWidth,
    this.color,
    this.semanticsLabel = 'Cargando',
    super.key,
  });

  final double size;

  /// Por defecto, un 10 % del tamaño (mínimo 2).
  final double? strokeWidth;
  final Color? color;
  final String semanticsLabel;

  @override
  State<MaterialLoader> createState() => _MaterialLoaderState();
}

class _MaterialLoaderState extends State<MaterialLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1333 * 5),
  );

  static final Animatable<double> _head = CurveTween(
    curve: const Interval(0.0, 0.5, curve: Curves.fastOutSlowIn),
  );
  static final Animatable<double> _tail = CurveTween(
    curve: const Interval(0.5, 1.0, curve: Curves.fastOutSlowIn),
  );

  @override
  void initState() {
    super.initState();
    _controller.repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color color = widget.color ?? Theme.of(context).colorScheme.primary;
    final double stroke =
        widget.strokeWidth ?? math.max(2.0, widget.size * 0.1);
    return Semantics(
      label: widget.semanticsLabel,
      child: RepaintBoundary(
        child: SizedBox.square(
          dimension: widget.size,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              // Una vuelta de «ciclo» dura 1333 ms; cinco ciclos completan el
              // patrón de desfase antes de repetirse.
              final double t = _controller.value;
              final double cycle = (t * 5) % 1.0;
              return CustomPaint(
                painter: _LoaderPainter(
                  head: _head.transform(cycle),
                  tail: _tail.transform(cycle),
                  offset: (t * 5).floorToDouble(),
                  rotation: t * 2,
                  color: color,
                  strokeWidth: stroke,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _LoaderPainter extends CustomPainter {
  _LoaderPainter({
    required this.head,
    required this.tail,
    required this.offset,
    required this.rotation,
    required this.color,
    required this.strokeWidth,
  });

  final double head;
  final double tail;
  final double offset;
  final double rotation;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = strokeWidth;
    final Rect rect =
        (Offset.zero & size).deflate(strokeWidth / 2);
    final double start = -math.pi / 2 +
        tail * 1.5 * math.pi +
        rotation * math.pi * 2 +
        offset * 0.5 * math.pi;
    final double sweep = math.max(head * 1.5 * math.pi - tail * 1.5 * math.pi,
        0.001);
    canvas.drawArc(rect, start, sweep, false, paint);
  }

  @override
  bool shouldRepaint(_LoaderPainter old) =>
      old.head != head ||
      old.tail != tail ||
      old.offset != offset ||
      old.rotation != rotation ||
      old.color != color ||
      old.strokeWidth != strokeWidth;
}

/// Indicador de carga por plataforma: el de Material en Android y el nativo
/// en iPhone.
class AdaptiveSpinner extends StatelessWidget {
  const AdaptiveSpinner({this.size = 40, this.color, super.key});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    if (usesCupertino) {
      return CupertinoActivityIndicator(radius: size / 2.4, color: color);
    }
    return MaterialLoader(size: size, color: color);
  }
}
