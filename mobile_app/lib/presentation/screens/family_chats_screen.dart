import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/models/family_circle.dart';
import '../../services/api_client.dart';
import '../../services/family_messages.dart';
import '../../state/family_state.dart';
import '../widgets/adaptive.dart';

const String abuseReportUrl = 'https://abuse.seismik.org/';

/// Entrada en la pestaña Familia: los chats viven en su propia pantalla.
class FamilyChatsEntryCard extends StatefulWidget {
  const FamilyChatsEntryCard({
    required this.family,
    required this.circle,
    super.key,
  });

  final FamilyState family;
  final FamilyCircle circle;

  @override
  State<FamilyChatsEntryCard> createState() => _FamilyChatsEntryCardState();
}

class _FamilyChatsEntryCardState extends State<FamilyChatsEntryCard> {
  void _open({String? chat}) {
    Navigator.of(context).push<void>(
      adaptiveRoute<void>(
        (_) => FamilyChatsScreen(
          family: widget.family,
          circle: widget.circle,
          openChat: chat,
        ),
        title: 'Chats',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Un aviso de mensaje tocado deja aquí el chat que hay que abrir.
    final String? pending = widget.family.pendingChat;
    if (pending != null) {
      widget.family.pendingChat = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _open(chat: pending);
      });
    }
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.chat_rounded)),
        title: const Text(
          'Chats',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: const Text(
          'Chat familiar y conversaciones individuales. Recibes un aviso '
          'cuando te escriben.',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: _open,
      ),
    );
  }
}

/// Lista de chats estilo WhatsApp: el grupo y cada familiar por separado.
class FamilyChatsScreen extends StatefulWidget {
  const FamilyChatsScreen({
    required this.family,
    required this.circle,
    this.openChat,
    super.key,
  });

  final FamilyState family;
  final FamilyCircle circle;

  /// `''` abre el grupo; otro valor abre el chat privado con ese familiar.
  final String? openChat;

  @override
  State<FamilyChatsScreen> createState() => _FamilyChatsScreenState();
}

class _FamilyChatsScreenState extends State<FamilyChatsScreen> {
  @override
  void initState() {
    super.initState();
    final String? chat = widget.openChat;
    if (chat != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        FamilyMember? peer;
        if (chat.isNotEmpty) {
          for (final FamilyMember member in widget.circle.members) {
            if (!member.isYou && member.memberId == chat) peer = member;
          }
        }
        if (chat.isEmpty || peer != null) _openConversation(peer);
      });
    }
  }

  void _openConversation(FamilyMember? peer) {
    final FamilyState family = widget.family;
    Navigator.of(context).push<void>(
      adaptiveRoute<void>(
        (_) => FamilyConversationScreen(
          api: family.seismik.api,
          uid: family.account!.uid,
          circleId: widget.circle.circleId,
          senderId: widget.circle.you!.memberId,
          peer: peer,
          title: peer == null
              ? widget.circle.circleName
              : family.nameFor(peer),
          hasSignal: family.seismik.hasSignal,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final FamilyState family = widget.family;
    final List<FamilyMember> peers = widget.circle.members
        .where((FamilyMember member) => !member.isYou)
        .toList(growable: false);
    return Scaffold(
      appBar: AppBar(title: const Text('Chats')),
      body: ListView(
        children: <Widget>[
          ListTile(
            leading: const CircleAvatar(child: Icon(Icons.groups_rounded)),
            title: Text(
              widget.circle.circleName,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              'Chat familiar · ${widget.circle.members.length} integrantes',
            ),
            onTap: () => _openConversation(null),
          ),
          const Divider(height: 1),
          for (final FamilyMember peer in peers)
            ListTile(
              leading: CircleAvatar(
                child: Text(_initial(family.nameFor(peer))),
              ),
              title: Text(
                family.nameFor(peer),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text('Conversación individual'),
              onTap: () => _openConversation(peer),
            ),
          if (peers.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Aún no hay otros familiares. Invita a alguien desde la '
                'pestaña Familia para escribirle aquí.',
              ),
            ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.flag_outlined),
            title: const Text('Informar un problema o abuso'),
            subtitle: const Text('Se abre abuse.seismik.org, atendido 24/7.'),
            onTap: () => launchUrl(
              Uri.parse(abuseReportUrl),
              mode: LaunchMode.externalApplication,
            ),
          ),
        ],
      ),
    );
  }

  static String _initial(String name) {
    final String trimmed = name.trim();
    return trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase();
  }
}

/// Una conversación (grupo o individual) con burbujas y compositor fijo abajo.
class FamilyConversationScreen extends StatefulWidget {
  const FamilyConversationScreen({
    required this.api,
    required this.uid,
    required this.circleId,
    required this.senderId,
    required this.title,
    this.peer,
    this.hasSignal = true,
    super.key,
  });

  final ApiClient api;
  final String uid, circleId, senderId, title;

  /// `null` = chat del grupo.
  final FamilyMember? peer;
  final bool hasSignal;

  @override
  State<FamilyConversationScreen> createState() =>
      _FamilyConversationScreenState();
}

class _FamilyConversationScreenState extends State<FamilyConversationScreen> {
  final TextEditingController _draft = TextEditingController();
  final ScrollController _scroll = ScrollController();
  late final FamilyMessages _messages = FamilyMessages(
    api: widget.api,
    uid: widget.uid,
    circleId: widget.circleId,
    senderId: widget.senderId,
    recipientId: widget.peer?.memberId,
  );
  Timer? _timer;
  late final AppLifecycleListener _lifecycle;
  bool _foreground = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onStateChange: (AppLifecycleState state) {
        _foreground = state == AppLifecycleState.resumed;
        if (_foreground) unawaited(_sync());
      },
    );
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (_foreground) unawaited(_sync());
    });
    unawaited(() async {
      try {
        await _messages.load();
      } on Object {
        _error = 'No se pudo leer la copia guardada de los mensajes.';
      }
      if (mounted) setState(() {});
      await _sync();
    }());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    _draft.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _sync() async {
    if (_busy || !mounted) return;
    setState(() => _busy = true);
    try {
      await _messages.sync(hasSignal: widget.hasSignal);
    } catch (_) {
      _error = 'No se pudo guardar. Revisa el almacenamiento del teléfono.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send() async {
    final String text = _draft.text;
    if (_busy || text.trim().isEmpty) return;
    setState(() => _error = null);
    try {
      await _messages.enqueue(text);
      _draft.clear();
    } catch (error) {
      setState(
        () => _error = error is ArgumentError
            ? 'Escribe entre 1 y 280 caracteres.'
            : error is StateError
            ? 'Tienes 50 mensajes pendientes. Revisa o cancela alguno.'
            : 'No se pudo guardar. Revisa el almacenamiento del teléfono.',
      );
      return;
    }
    if (mounted) await _sync();
  }

  Future<void> _setBlocked(bool blocked) async {
    final FamilyMember? peer = widget.peer;
    if (peer == null) return;
    try {
      await widget.api.setFamilyMessageBlock(peer.memberId, blocked);
      if (mounted) {
        _snack(
          blocked
              ? 'Mensajes bloqueados. No oculta los avisos de seguridad.'
              : 'Mensajes permitidos.',
        );
      }
    } catch (_) {
      if (mounted) {
        _snack('No se pudo actualizar el bloqueo. Inténtalo con conexión.');
      }
    }
  }

  /// Abre abuse.seismik.org con un enlace firmado: el sitio sabe en qué chat y
  /// contra quién, pero nunca recibe el nombre ni el correo de quien reporta.
  Future<void> _reportAbuse({String? targetId}) async {
    try {
      final Uri link = await widget.api.createAbuseReportLink(
        targetId: targetId ?? widget.peer?.memberId,
      );
      await launchUrl(link, mode: LaunchMode.externalApplication);
    } catch (_) {
      // Sin sesión o sin conexión: el canal público sigue disponible, aunque
      // sin saber de qué chat viene el reporte.
      await launchUrl(
        Uri.parse(abuseReportUrl),
        mode: LaunchMode.externalApplication,
      );
    }
  }

  void _snack(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  List<_Bubble> _bubbles() {
    final List<_Bubble> items = <_Bubble>[
      for (final Map<String, dynamic> m in _messages.received)
        _Bubble(
          text: m['text'].toString(),
          mine: m['is_you'] == true || m['sender_id'] == widget.senderId,
          sender: m['display_name']?.toString() ?? '',
          senderId: m['sender_id']?.toString(),
          at: DateTime.tryParse(
            '${m['created_at'] ?? m['accepted_at'] ?? ''}',
          ),
        ),
    ];
    items.sort(
      (_Bubble a, _Bubble b) => (a.at ?? DateTime.fromMillisecondsSinceEpoch(0))
          .compareTo(b.at ?? DateTime.fromMillisecondsSinceEpoch(0)),
    );
    for (final Map<String, dynamic> m in _messages.pending) {
      items.add(
        _Bubble(
          text: m['text'].toString(),
          mine: true,
          pendingId: m['message_id'].toString(),
          at: DateTime.tryParse('${m['created_at'] ?? ''}'),
        ),
      );
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final List<_Bubble> items = _bubbles();
    final bool group = widget.peer == null;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: <Widget>[
          PopupMenuButton<String>(
            onSelected: (String value) {
              switch (value) {
                case 'block':
                  unawaited(_setBlocked(true));
                case 'unblock':
                  unawaited(_setBlocked(false));
                case 'abuse':
                  unawaited(_reportAbuse());
                case 'refresh':
                  unawaited(_sync());
              }
            },
            itemBuilder: (_) => <PopupMenuEntry<String>>[
              const PopupMenuItem<String>(
                value: 'refresh',
                child: Text('Actualizar'),
              ),
              if (!group) ...const <PopupMenuEntry<String>>[
                PopupMenuItem<String>(
                  value: 'block',
                  child: Text('Bloquear mensajes'),
                ),
                PopupMenuItem<String>(
                  value: 'unblock',
                  child: Text('Permitir mensajes'),
                ),
              ],
              const PopupMenuItem<String>(
                value: 'abuse',
                child: Text('Informar un abuso'),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: items.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: Text(
                        'Todavía no hay mensajes. Los mensajes vencen en 24 horas.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scroll,
                    reverse: true,
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                    itemCount: items.length,
                    itemBuilder: (BuildContext context, int index) {
                      final _Bubble bubble = items[items.length - 1 - index];
                      return _BubbleView(
                        bubble: bubble,
                        showSender: group && !bubble.mine,
                        onReport: bubble.mine || bubble.senderId == null
                            ? null
                            : () => unawaited(
                                _reportAbuse(targetId: bubble.senderId),
                              ),
                        onCancelPending: bubble.pendingId == null
                            ? null
                            : () async {
                                try {
                                  await _messages.cancel(bubble.pendingId!);
                                  if (mounted) setState(() {});
                                } on Object {
                                  if (mounted) {
                                    _snack('No se pudo cancelar el envío.');
                                  }
                                }
                              },
                      );
                    },
                  ),
          ),
          if (_messages.notice != null || _error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Text(
                _error ?? _messages.notice!,
                style: TextStyle(
                  color: _error != null
                      ? colors.error
                      : colors.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
            ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 8, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _draft,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 280,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: group
                            ? 'Mensaje para tu familia'
                            : 'Mensaje para ${widget.title}',
                        counterText: '',
                        filled: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    tooltip: 'Enviar',
                    onPressed: _busy ? null : _send,
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bubble {
  const _Bubble({
    required this.text,
    required this.mine,
    this.sender = '',
    this.senderId,
    this.at,
    this.pendingId,
  });
  final String text, sender;
  final String? senderId;
  final bool mine;
  final DateTime? at;
  final String? pendingId;
}

class _BubbleView extends StatelessWidget {
  const _BubbleView({
    required this.bubble,
    required this.showSender,
    this.onCancelPending,
    this.onReport,
  });

  final _Bubble bubble;
  final bool showSender;
  final VoidCallback? onCancelPending;

  /// Mantener pulsado un mensaje ajeno ofrece informarlo como abuso.
  final VoidCallback? onReport;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final bool mine = bubble.mine;
    final DateTime? at = bubble.at?.toLocal();
    final String time = at == null
        ? ''
        : '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        child: GestureDetector(
          onLongPress: onReport == null
              ? null
              : () async {
                  final bool? confirm = await showDialog<bool>(
                    context: context,
                    builder: (BuildContext dialogContext) => AlertDialog(
                      title: const Text('Informar un abuso'),
                      content: const Text(
                        'Se abrirá un asistente para contar qué pasó. No '
                        'compartimos tu nombre con la otra persona ni con tu '
                        'familia.',
                      ),
                      actions: <Widget>[
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext, false),
                          child: const Text('Cancelar'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(dialogContext, true),
                          child: const Text('Continuar'),
                        ),
                      ],
                    ),
                  );
                  if (confirm ?? false) onReport!();
                },
          child: Container(
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
          decoration: BoxDecoration(
            color: mine ? colors.primaryContainer : colors.surfaceContainerHigh,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(mine ? 16 : 4),
              bottomRight: Radius.circular(mine ? 4 : 16),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (showSender && bubble.sender.isNotEmpty)
                Text(
                  bubble.sender,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: colors.primary,
                  ),
                ),
              Text(bubble.text),
              const SizedBox(height: 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  if (bubble.pendingId != null) ...<Widget>[
                    Icon(
                      Icons.schedule,
                      size: 12,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    GestureDetector(
                      onTap: onCancelPending,
                      child: Text(
                        'Pendiente · cancelar',
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ] else
                    Text(
                      time,
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }
}
