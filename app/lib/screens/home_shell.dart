import 'package:flutter/material.dart';

import '../services/diagnostics.dart';
import '../widgets/feedback_sheet.dart';

import '../services/api.dart';
import '../services/conduct_api.dart';
import '../services/friends_api.dart';
import '../services/places_api.dart';
import '../theme.dart';
import '../widgets/castle.dart';
import '../widgets/module_rail.dart';
import '../widgets/update_banner.dart';
import 'discover_screen.dart';
import 'friends_screen.dart';
import 'home_screen.dart';
import 'house_rules_screen.dart';
import 'spots_screen.dart';
import 'talk_screen.dart';
import 'you_screen.dart';

/// An extra module page on the rail (Circles, Search, Events, Market).
/// [build] gets `open(module)` so a page can jump to another module (1 Ideas, 2 Pitches, 3 Herd, 4 Search, 5 Events, 6 Market).
class ShellPage {
  const ShellPage(this.item, this.build);
  final RailItem item;
  final Widget Function(void Function(int module) open) build;
}

/// The app shell: every destination lives on the left rail (no bottom bar).
/// Home (Your day) · Discover · Talk · You · Friends · Spots, then any extra modules.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.onStatusChanged, this.extras = const []});
  final VoidCallback onStatusChanged;
  final List<ShellPage> extras;
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with SingleTickerProviderStateMixin {
  int _tab = 0;
  bool _talkBadge = false;
  bool _friendsBadge = false;
  final _opened = <int>{0, 1, 2, 3, 4, 5}; // extra modules are built the first time they're opened

  /// Which view Discover shows: 0 = people, 1 = posts. Home can switch it.
  final discoverMode = ValueNotifier<int>(0);

  // Bumped to make a tab reload its data when you switch to it.
  final _refresh = [ValueNotifier<int>(0), ValueNotifier<int>(0), ValueNotifier<int>(0), ValueNotifier<int>(0), ValueNotifier<int>(0), ValueNotifier<int>(0)];

  // walking into a room: the new tab comes forward out of the shadows
  late final AnimationController _enter = AnimationController(vsync: this, duration: const Duration(milliseconds: 1150), value: 1);

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    Castle.view.value = 0;
    _checkBadge();
    PlacesApi.refreshMyLocation(); // distances use where you are now, not where you signed up
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkHouseRules());
  }

  /// Every member accepts the house rules once ("I'm in") before using the app.
  Future<void> _checkHouseRules() async {
    try {
      final r = await ConductApi.houseRules();
      if (r['accepted'] == true || !mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => HouseRulesScreen(rules: List<Map<String, dynamic>>.from(
            (r['rules'] as List).map((e) => Map<String, dynamic>.from(e as Map)))),
      ));
    } catch (_) {}
  }

  Future<void> _checkBadge() async {
    // Talk is the one inbox: dating matches and friends both.
    try {
      final ms = await Api.myMatches();
      final fr = await FriendsApi.friends();
      final waiting = ms.any((m) => m['last_message'] != null && m['last_from_me'] == false) ||
          fr.any((f) => f['last_message'] != null && f['last_from_me'] == false);
      if (mounted) setState(() => _talkBadge = waiting);
    } catch (_) {}
    // Friends is just your list, so its badge is only pending friend requests.
    try {
      final req = await FriendsApi.requests();
      if (mounted) setState(() => _friendsBadge = req.isNotEmpty);
    } catch (_) {}
  }

  void goTab(int i, {int? discover}) {
    if (discover != null) discoverMode.value = discover;
    if (i != _tab) {
      Castle.view.value = i; // the walls walk you to that room
      _enter.forward(from: 0);
    }
    setState(() {
      _tab = i;
      _opened.add(i);
    });
    if (i < _refresh.length) _refresh[i].value++;
    _checkBadge();
  }

  /// Extra module 1..n → rail index 6..
  void _openModule(int module) => goTab(5 + module);

  @override
  Widget build(BuildContext context) {
    final items = [
      const RailItem('Home', Icons.home_outlined, Icons.home_rounded, brandMark: true),
      const RailItem('Discover', Icons.radar_outlined, Icons.radar),
      RailItem('Talk', Icons.chat_bubble_outline, Icons.chat_bubble, badge: _talkBadge),
      const RailItem('You', Icons.person_outline, Icons.person),
      RailItem('Friends', Icons.people_outline, Icons.people, badge: _friendsBadge),
      const RailItem('Spots', Icons.place_outlined, Icons.place),
      for (final e in widget.extras) e.item,
    ];
    Diagnostics.tab = items[_tab.clamp(0, items.length - 1)].label;
    return Scaffold(
      body: Column(children: [
        const UpdateBanner(),
        Expanded(
          child: Row(children: [
            ModuleRail(
              items: items,
              index: _tab,
              onTap: (i) => goTab(i),
              dividerAfter: widget.extras.isEmpty ? null : 5,
              // testers get "Make a suggestion" and "Report a problem" buttons at the bottom of the rail
              footer: widget.extras.isEmpty
                  ? const []
                  : [
                      IconButton(
                        tooltip: 'Make a suggestion',
                        color: B.gold,
                        onPressed: () => showFeedbackSheet(context, suggestion: true),
                        icon: const Icon(Icons.lightbulb_outline, size: 22),
                      ),
                      IconButton(
                        tooltip: 'Report a problem',
                        color: B.gold,
                        onPressed: () => showFeedbackSheet(context),
                        icon: const Icon(Icons.bug_report_outlined, size: 22),
                      ),
                    ],
            ),
            Expanded(
              child: Stack(fit: StackFit.expand, children: [
                // The skyline: sits behind every page, never behind the rail (the rail is a
                // sibling of this Expanded, painted opaque on top of its own panel color).
                Container(
                  color: B.bg,
                  child: Image.asset('assets/backgrounds/skyline.jpg', fit: BoxFit.cover, alignment: Alignment.topCenter),
                ),
                SafeArea(
                  left: false,
                  child: AnimatedBuilder(
                    animation: _enter,
                    builder: (context, stack) {
                      final e = Curves.easeOutCubic.transform(((_enter.value - 0.62) / 0.38).clamp(0.0, 1.0).toDouble());
                      return Opacity(
                        opacity: e,
                        child: Transform.scale(scale: 0.96 + 0.04 * e, child: stack),
                      );
                    },
                    child: IndexedStack(index: _tab, children: [
                      HomeScreen(refresh: _refresh[0], goTab: goTab),
                      DiscoverScreen(refresh: _refresh[1], mode: discoverMode),
                      TalkScreen(refresh: _refresh[2], onChanged: _checkBadge),
                      YouScreen(onStatusChanged: widget.onStatusChanged),
                      FriendsScreen(refresh: _refresh[4], onChanged: _checkBadge),
                      SpotsScreen(refresh: _refresh[5]),
                      for (var i = 0; i < widget.extras.length; i++)
                        _opened.contains(6 + i) ? widget.extras[i].build(_openModule) : const SizedBox.shrink(),
                    ]),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}
