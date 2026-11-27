import 'package:flutter/material.dart';

const privacyChoiceVersion = '2026-11-26.1';
const collaborativeDisclosure =
    'La detección colaborativa es voluntaria. Lee el acelerómetro y envía a Seismik '
    'resúmenes de sacudidas candidatas, hora, ubicación e identificador de instalación. '
    'No envía lecturas crudas continuamente. El modo en segundo plano también funciona '
    'con la pantalla apagada, muestra una notificación permanente y consume batería y datos. '
    'Puedes desactivar cada modo en Ajustes; hacerlo no desactiva las alertas sísmicas.';

Future<bool> confirmCollaborativeParticipation(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Participación voluntaria'),
        content: const SingleChildScrollView(
          child: Text(collaborativeDisclosure),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Ahora no'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Autorizar participación'),
          ),
        ],
      ),
    ) ??
    false;
