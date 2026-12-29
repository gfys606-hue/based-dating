import 'package:flutter/material.dart';

import '../services/api.dart';
import '../services/friends_api.dart';
import '../services/pitches_api.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'chat_screen.dart';
import 'friends_screen.dart' show FriendChatScreen;
import 'pitches_screen.dart' show PitchChatScreen;

/// Sheet to start (or jump back into) a conversation with any friend — not just ones
/// that already have a message. Opened from the "New message" button in Talk.
Future<void> _showNewMessageSheet(BuildContext context, VoidCallback onOpened) async {
  List<Map<String, dynamic>> friends;
  try {
    friends = await FriendsApi.friends();
  } catch (_) {
    friends = [];
  }
  if (!context.mounted) return;
  var query = '';
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final q = query.trim().toLowerCase();
        final shown = q.isEmpty ? friends : friends.where((f) => (f['name'] as String).toLowerCase().contains(q)).toList();
        return DraggableScrollableSheet(
          initialChildSize: 0.75,
          minChildSize: 0.4,
          maxChildSize: 0.95,
          expand: false,
          builder: (ctx, scrollController) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('New message', style: B.heading(22)),
                const SizedBox(height: 12),
                TextField(
                  autofocus: false,
                  decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Find a friend'),
                  onChanged: (v) => set(() => query = v),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: friends.isEmpty
                      ? Center(
                          child: Text('No friends yet. Add one from their profile first.',
                              textAlign: TextAlign.center, style: TextStyle(color: B.muted)),
                        )
                      : ListView.separated(
                          controller: scrollController,
                          itemCount: shown.length,
                          separatorBuilder: (_, __) => Divider(height: 1, color: B.fill),
                          itemBuilder: (_, i) {
                            final f = shown[i];
                            return ListTile(
                              leading: Avatar(path: f['photo'] as String?, size: 42),
                              title: Text(f['name'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
                              trailing: f['is_inner'] == true ? Icon(Icons.star, size: 15, color: B.goldInk) : null,
                              onTap: () async {
                                Navigator.pop(ctx);
                                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => FriendChatScreen(friend: f)));
                                onOpened();
                              },
                            );
                          },
                        ),
                ),
              ]),
            ),
          ),
        );
      },
    ),
  );
}

/// Talk: one inbox. Matches that still need a call sit on top as timer tiles, then every
/// conversation — dating matches and friends both, newest message first. (Later: sellers and
/// groups share this same inbox.)
class TalkScreen extends StatefulWidget {
  const TalkScreen({super.key, required this.refresh, this.onChanged});
  final ValueNotifier<int> refresh;
  final VoidCallback? onChanged;
  @override
  State<TalkScreen> createState() => _TalkScreenState();
}

/// One row in the inbox, however it got here.
class _Convo {
  _Convo.match(this.raw)
      : kind = 'match',
        name = raw['other_name'] as String,
        photo = raw['other_photo'] as String?,
        lastMessage = raw['last_message'] as String?,
        lastFromMe = raw['last_from_me'] == true,
        at = DateTime.parse((raw['last_message_at'] ?? raw['created_at']) as String);

  _Convo.friend(this.raw)
      : kind = 'friend',
        name = raw['name'] as String,
        photo = raw['photo'] as String?,
        lastMessage = raw['last_message'] as String?,
        lastFromMe = raw['last_from_me'] == true,
        at = DateTime.parse((raw['last_at'] ?? raw['since']) as String);

  _Convo.pitch(this.raw)
      : kind = 'pitch',
        name = raw['other_name'] as String,
        photo = raw['other_photo'] as String?,
        lastMessage = raw['last_message'] as String?,
        lastFromMe = raw['last_from_me'] == true,
        at = DateTime.parse((raw['last_message_at'] ?? raw['created_at']) as String);

  final String kind;
  final Map<String, dynamic> raw;
  final String name;
  final String? photo;
  final String? lastMessage;
  final bool lastFromMe;
  final DateTime at;
}

class _TalkScreenState extends State<TalkScreen> {
  late Future<List<List<Map<String, dynamic>>>> _data = _fetch();

  static Future<List<List<Map<String, dynamic>>>> _fetch() =>
      Future.wait([Api.myMatches(), FriendsApi.friends(), PitchesApi.threads()]);

  @override
  void initState() {
    super.initState();
    widget.refresh.addListener(_reload);
  }

  @override
  void dispose() {
    widget.refresh.removeListener(_reload);
    super.dispose();
  }

  void _reload() => setState(() => _data = _fetch());

  Future<void> _open(_Convo c) async {
    if (c.kind == 'match') {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChatScreen(match: c.raw)));
    } else if (c.kind == 'pitch') {
      await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => PitchChatScreen(threadId: c.raw['thread_id'] as String, title: c.name)));
    } else {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => FriendChatScreen(friend: c.raw)));
    }
    _reload();
    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: FutureBuilder(
        future: _data,
        builder: (context, snap) {
          final matches = snap.data?[0] ?? [];
          // Talk is an inbox of actual conversations, not the whole friends list (that's the
          // Friends screen) — only include a friend here once a message has gone either way.
          final friends = (snap.data?[1] ?? []).where((f) => f['last_message'] != null).toList();
          // Same rule for pitch chats ("Let's talk" on a pitch) -- they used to live only inside
          // Pitches, easy to lose track of; now any pitch chat with a message shows up here too.
          final pitchThreads = (snap.data?[2] ?? []).where((t) => t['last_message'] != null).toList();
          final needCall = matches.where((m) => m['call_done'] != true).toList()
            ..sort((a, b) => hoursLeft(a).compareTo(hoursLeft(b)));
          final convos = <_Convo>[
            for (final m in matches) _Convo.match(m),
            for (final f in friends) _Convo.friend(f),
            for (final t in pitchThreads) _Convo.pitch(t),
          ]..sort((a, b) => b.at.compareTo(a.at));
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, B.navClearance),
            children: [
              Row(children: [
                Expanded(child: Text('Talk', style: B.display(32))),
                IconButton(
                  tooltip: 'New message',
                  icon: const Icon(Icons.add_comment_outlined),
                  onPressed: () => _showNewMessageSheet(context, () {
                    _reload();
                    widget.onChanged?.call();
                  }),
                ),
              ]),
              const SizedBox(height: 14),
              if (snap.connectionState != ConnectionState.done)
                const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
              if (needCall.isNotEmpty) ...[
                SectionLabel('Swap voice notes', color: B.urgent),
                const SizedBox(height: 10),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.05,
                  children: [for (final m in needCall) TimerTile(match: m, onTap: () => _open(_Convo.match(m)))],
                ),
                const SizedBox(height: 18),
              ],
              const SectionLabel('Conversations'),
              const SizedBox(height: 10),
              if (convos.isEmpty && snap.connectionState == ConnectionState.done)
                Container(
                  padding: const EdgeInsets.all(30),
                  decoration: B.cardBox(),
                  child: Text(
                      'No conversations yet. Like someone in Discover, add a friend from their profile, '
                      'or tap the message icon above to message a friend directly.',
                      textAlign: TextAlign.center, style: TextStyle(color: B.muted)),
                ),
              if (convos.isNotEmpty)
                Container(
                  decoration: B.cardBox(),
                  clipBehavior: Clip.antiAlias,
                  child: Column(children: [
                    for (var i = 0; i < convos.length; i++) ...[
                      if (i > 0) Divider(height: 1, color: B.fill),
                      _Row(convo: convos[i], onTap: () => _open(convos[i])),
                    ],
                  ]),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.convo, required this.onTap});
  final _Convo convo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final match = convo.kind == 'match' ? convo.raw : null;
    final done = match?['call_done'] == true;
    final urgent = match != null && !done && hoursLeft(match) < 24;
    final theirTurn = convo.lastMessage != null && !convo.lastFromMe;
    final preview = convo.lastMessage == null
        ? (match?['icebreaker'] as String? ?? 'Say hi')
        : '${convo.lastFromMe ? 'You: ' : ''}${convo.lastMessage}';
    final (bg, fg) = urgent ? (B.urgentSoft, B.urgent) : done ? (B.okSoft, B.okInk) : (B.fill, B.ink2);

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(children: [
          Avatar(path: convo.photo, size: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(convo.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
                if (convo.kind == 'friend' && convo.raw['is_inner'] == true) ...[
                  const SizedBox(width: 5),
                  Icon(Icons.star, size: 14, color: B.goldInk),
                ],
              ]),
              Text(preview,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: theirTurn ? B.ink : B.muted, fontWeight: theirTurn ? FontWeight.w700 : FontWeight.w400)),
            ]),
          ),
          const SizedBox(width: 8),
          if (match != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
              child: Text(callCountdown(match), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(color: B.fill, borderRadius: BorderRadius.circular(999)),
              child: Text(convo.kind == 'pitch' ? 'Pitch' : 'Friend',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: B.ink2)),
            ),
        ]),
      ),
    );
  }
}
