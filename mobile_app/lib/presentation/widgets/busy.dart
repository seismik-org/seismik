import 'package:flutter/material.dart';

typedef BusyRun = Future<void> Function(Future<void> Function() action);

class Busy extends StatefulWidget {
  const Busy({required this.builder, super.key});

  final Widget Function(BuildContext context, bool busy, BusyRun run) builder;

  @override
  State<Busy> createState() => _BusyState();
}

class _BusyState extends State<Busy> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _busy, _run);
}

class Spinner extends StatelessWidget {
  const Spinner({this.size = 18, super.key});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: const CircularProgressIndicator(strokeWidth: 2),
  );
}
