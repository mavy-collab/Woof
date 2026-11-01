import 'dart:async';
import 'package:flutter/material.dart';
import '../services/backend.dart';
import '../services/chat_service.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/dog.dart';

Companion _companionOf(String name) => companions.firstWhere((c) => c.name == name, orElse: () => companions.first);

String _two(int n) => n.toString().padLeft(2, '0');

/// « 14h05 » aujourd'hui, sinon « 3/11 ».
String chatTime(DateTime d, DateTime now) {
  final l = d.toLocal();
  if (l.year == now.year && l.month == now.month && l.day == now.day) return '${_two(l.hour)}h${_two(l.minute)}';
  return '${l.day}/${l.month}';
}

/// Les discussions : elles s'ouvrent quand on envoie (ou reçoit) un os.
class ChatsScreen extends StatefulWidget {
  const ChatsScreen({super.key});

  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen> {
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    chats.refresh();
    _poll = Timer.periodic(const Duration(seconds: 10), (_) => chats.refresh());
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(children: [
              const TopBar('Discussions'),
              Expanded(
                child: ListenableBuilder(
                  listenable: chats,
                  builder: (context, _) {
                    if (!chats.loaded) return const Center(child: CircularProgressIndicator(color: C.green));
                    if (chats.list.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 18),
                        child: Center(
                          child: Text(
                              'Pas encore de discussion.\nElle s’ouvre quand vous envoyez un os à un chien croisé en balade : vous pouvez alors lui laisser un petit mot.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 15, color: C.grey, height: 1.4)),
                        ),
                      );
                    }
                    final now = DateTime.now();
                    return ListView(padding: const EdgeInsets.only(top: 6, bottom: 8), children: [
                      for (final c in chats.list) _ChatTile(c, now),
                      const SizedBox(height: 8),
                      const Text('Les messages sont effacés au bout de 90 jours. Vous pouvez signaler ou bloquer quelqu’un à tout moment.',
                          textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: C.grey, height: 1.35)),
                    ]);
                  },
                ),
              ),
            ]),
          ),
        ),
      );
}

class _ChatTile extends StatelessWidget {
  final Conversation c;
  final DateTime now;
  const _ChatTile(this.c, this.now);

  @override
  Widget build(BuildContext context) {
    final unread = c.unread > 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Pressable(
        onTap: () async {
          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChatScreen(c)));
          chats.refresh();
        },
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: softShadow),
          child: Row(children: [
            Container(
              width: 52,
              height: 52,
              decoration: const BoxDecoration(color: C.tint, shape: BoxShape.circle),
              child: ClipOval(child: Center(child: Dog(_companionOf(c.companion), size: 44, headOnly: true))),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5, color: C.ink)),
                Text(c.lastBody ?? 'Un os a ouvert la discussion',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: unread ? FontWeight.w800 : FontWeight.w600,
                        color: unread ? C.ink : C.grey)),
              ]),
            ),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(chatTime(c.lastAt, now), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: C.grey)),
              if (unread) ...[
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(color: C.green, borderRadius: BorderRadius.circular(10)),
                  child: Text('${c.unread}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white)),
                ),
              ],
            ]),
          ]),
        ),
      ),
    );
  }
}

/// Une discussion avec une personne croisée.
class ChatScreen extends StatefulWidget {
  final Conversation conversation;
  const ChatScreen(this.conversation, {super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  List<ChatMessage> _messages = const [];
  Timer? _poll;
  bool _loading = true, _sending = false;
  String? _problem;

  Conversation get _c => widget.conversation;

  @override
  void initState() {
    super.initState();
    _load();
    _poll = Timer.periodic(const Duration(seconds: 5), (_) => _load());
  }

  @override
  void dispose() {
    _poll?.cancel();
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await backend.messages(_c.id);
      if (!mounted) return;
      final grew = list.length != _messages.length;
      setState(() {
        _messages = list;
        _loading = false;
        _problem = null;
      });
      if (grew) _toBottom();
    } on BackendFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (_messages.isEmpty) _problem = e.message;
      });
    }
  }

  void _toBottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
      });

  Future<void> _send() async {
    final body = _text.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await backend.sendMessage(_c.id, body);
      _text.clear();
      await _load();
    } on BackendFailure catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _report() async {
    final reason = await showDialog<String>(context: context, builder: (_) => const _ReportDialog());
    if (reason == null) return;
    try {
      await backend.reportConversation(_c.id, reason);
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Merci. La personne est bloquée et le signalement est enregistré.')));
    } on BackendFailure catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _block() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Bloquer ${_c.name} ?'),
        content: const Text('Vous ne pourrez plus vous écrire ni vous envoyer d’os. C’est définitif.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Bloquer', style: TextStyle(color: C.red, fontWeight: FontWeight.w800))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await backend.blockConversation(_c.id);
      if (mounted) Navigator.pop(context);
    } on BackendFailure catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 8, 0),
            child: Row(children: [
              Expanded(child: TopBar(_c.name)),
              PopupMenuButton<String>(
                tooltip: 'Plus',
                icon: const Icon(Icons.more_vert, color: C.green),
                onSelected: (v) => v == 'report' ? _report() : _block(),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'report', child: Text('Signaler')),
                  PopupMenuItem(value: 'block', child: Text('Bloquer')),
                ],
              ),
            ]),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: C.green))
                : _problem != null
                    ? Center(child: Text(_problem!, style: const TextStyle(color: C.grey)))
                    : _messages.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 28),
                            child: Center(
                              child: Text('Un os a ouvert la discussion. Dites bonjour !',
                                  textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: C.grey)),
                            ),
                          )
                        : ListView.builder(
                            controller: _scroll,
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                            itemCount: _messages.length,
                            itemBuilder: (_, i) => _Bubble(_messages[i], now),
                          ),
          ),
          if (_c.unavailable)
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Text('Cette conversation n’est plus disponible.',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: C.grey)),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 12, 12),
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(
                  child: TextField(
                    controller: _text,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: chatMaxLength,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      hintText: 'Votre message',
                      counterText: '',
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none),
                    ),
                    onSubmitted: (_) => _send(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Envoyer',
                  style: IconButton.styleFrom(backgroundColor: C.green, foregroundColor: Colors.white),
                  onPressed: _sending ? null : _send,
                  icon: const Icon(Icons.send_rounded),
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final ChatMessage m;
  final DateTime now;
  const _Bubble(this.m, this.now);

  @override
  Widget build(BuildContext context) => Align(
        alignment: m.mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.fromLTRB(14, 9, 14, 7),
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
          decoration: BoxDecoration(
            color: m.mine ? C.green : Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: m.mine ? null : softShadow,
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(m.body,
                  style: TextStyle(fontSize: 15.5, height: 1.3, color: m.mine ? Colors.white : C.ink)),
            ),
            const SizedBox(height: 2),
            Text(chatTime(m.at, now),
                style: TextStyle(fontSize: 11, color: m.mine ? const Color(0xB3FFFFFF) : C.grey)),
          ]),
        ),
      );
}

class _ReportDialog extends StatefulWidget {
  const _ReportDialog();

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  static const reasons = ['Harcèlement ou insultes', 'Spam ou publicité', 'Contenu choquant', 'Autre'];
  String _reason = reasons.first;

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Signaler cette personne'),
        content: RadioGroup<String>(
          groupValue: _reason,
          onChanged: (v) => setState(() => _reason = v ?? _reason),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final r in reasons) RadioListTile<String>(value: r, title: Text(r), contentPadding: EdgeInsets.zero),
            const SizedBox(height: 6),
            const Text('Elle sera aussi bloquée. La discussion est conservée pour examen.',
                style: TextStyle(fontSize: 12.5, color: C.grey)),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
          TextButton(
              onPressed: () => Navigator.pop(context, _reason),
              child: const Text('Signaler', style: TextStyle(color: C.red, fontWeight: FontWeight.w800))),
        ],
      );
}
