import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../brand.dart';
import '../services/api.dart';
import '../services/push.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'activity_screen.dart';
import '../widgets/feedback_sheet.dart';
import 'admin_review_screen.dart';
import 'edit_profile_screen.dart';
import 'goals_screen.dart';
import 'house_rules_screen.dart';
import 'intents_screen.dart';
import 'invite_screens.dart';
import 'membership_screen.dart';
import 'venue_screens.dart';
import '../services/venue_api.dart';
import '../services/invites_api.dart';
import '../services/membership_api.dart';
import 'profile_view_screen.dart';
import 'tester_invites_screen.dart';
import 'tally_screen.dart';

/// Green / yellow / red: how visible your activity is keeping you, with one tip.
/// Hidden unless Based switches it on in The door.
class _ActivityLight extends StatelessWidget {
  const _ActivityLight();
  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: InvitesApi.myActivity().catchError((_) => <String, dynamic>{}),
        builder: (context, snap) {
          final a = snap.data;
          if (a == null || a['show'] != true) return const SizedBox.shrink();
          final color = switch (a['light']) {
            'green' => B.good,
            'yellow' => B.caution,
            _ => B.bad,
          };
          final label = switch (a['light']) { 'green' => 'You\'re seen', 'yellow' => 'Slipping a little', _ => 'Mostly hidden' };
          return Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: B.cardBox(),
              child: Row(children: [
                Container(width: 14, height: 14, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    if (a['tip'] != null) Text(a['tip'] as String, style: TextStyle(color: B.muted, fontSize: 13, height: 1.35)),
                  ]),
                ),
              ]),
            ),
          );
        },
      );
}

/// You: your profile and account.
class YouScreen extends StatelessWidget {
  const YouScreen({super.key, required this.onStatusChanged});
  final VoidCallback onStatusChanged;

  @override
  Widget build(BuildContext context) {
    Widget row(IconData icon, String label, VoidCallback onTap, {Color? color}) => ListTile(
          leading: Icon(icon, color: color ?? B.ink2),
          title: Text(label, style: TextStyle(color: color ?? B.ink, fontSize: 16)),
          onTap: onTap,
        );

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, B.navClearance),
      children: [
        Row(children: [
          Expanded(child: Text('You', style: B.display(32))),
          // Owner only, for testing: the analytics page on the website. (Temporary; the page will
          // get its own separate entrance later.)
          FutureBuilder(
            future: Api.myProfile(),
            builder: (context, snap) => snap.data?['is_admin'] == true
                ? IconButton(
                    tooltip: 'Analytics (website)',
                    icon: Icon(Icons.query_stats, color: B.goldInk),
                    onPressed: () => launchUrl(Uri.parse('https://based-social.com/admin/'), mode: LaunchMode.externalApplication),
                  )
                : const SizedBox.shrink(),
          ),
        ]),
        const SizedBox(height: 16),
        InkWell(
          borderRadius: BorderRadius.circular(4),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProfileViewScreen(userId: Api.me))),
          child: Ink(
            padding: const EdgeInsets.all(14),
            decoration: B.cardBox(),
            child: Row(children: [
              FutureBuilder(
                future: Api.myPhotos(),
                builder: (context, snap) {
                  final approved = (snap.data ?? const <Map<String, dynamic>>[])
                      .where((p) => p['review_status'] == 'approved')
                      .toList()
                    ..sort((a, b) => (a['position'] as int).compareTo(b['position'] as int));
                  return Avatar(path: approved.isEmpty ? null : approved.first['storage_path'] as String?, size: 60);
                },
              ),
              SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Your profile', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                  Text('See it the way others do', style: TextStyle(color: B.muted, fontSize: 13)),
                ]),
              ),
              Icon(Icons.chevron_right, color: B.muted),
            ]),
          ),
        ),
        const _ActivityLight(),
        const SizedBox(height: 10),
        Container(
          decoration: B.cardBox(),
          clipBehavior: Clip.antiAlias,
          child: Material(
            color: B.card,
            child: Column(children: [
              row(Icons.edit_outlined, 'Edit profile', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EditProfileScreen()))),
              Divider(height: 1, color: B.fill),
              row(Icons.travel_explore_outlined, 'What I\'m up for', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const IntentsScreen()))),
              Divider(height: 1, color: B.fill),
              row(Icons.vpn_key_outlined, 'Invite friends', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyInvitesScreen()))),
              Divider(height: 1, color: B.fill),
              row(Icons.flag_outlined, 'Goals & challenges', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GoalsScreen()))),
              Divider(height: 1, color: B.fill),
              row(Icons.bug_report_outlined, 'Report a problem', () => showFeedbackSheet(context)),
              Divider(height: 1, color: B.fill),
              row(Icons.workspace_premium_outlined, 'Membership', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MembershipScreen()))),
              Divider(height: 1, color: B.fill),
              row(Icons.public_outlined, 'Real-world tally', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TallyScreen()))),
              Divider(height: 1, color: B.fill),
              row(Icons.gavel_outlined, 'House rules & your standing',
                  () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StandingScreen()))),
              if (kVenuesEnabled)
                FutureBuilder(
                  future: Future.wait([
                    VenueApi.myVenues().catchError((_) => <Map<String, dynamic>>[]),
                    VenueApi.myBars().catchError((_) => <Map<String, dynamic>>[]),
                  ]),
                  builder: (context, snap) {
                    final venues = snap.data?[0] ?? const <Map<String, dynamic>>[];
                    final bars = snap.data?[1] ?? const <Map<String, dynamic>>[];
                    return Column(children: [
                      for (final v in venues) ...[
                        Divider(height: 1, color: B.fill),
                        row(Icons.storefront_outlined,
                            'My venue: ${v['name']}${((v['pending_tables'] as int? ?? 0) > 0) ? ' · ${v['pending_tables']} new' : ''}',
                            () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MyVenueScreen(venue: v)))),
                      ],
                      Divider(height: 1, color: B.fill),
                      row(Icons.local_bar_outlined, 'I run a venue',
                          () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const VenueApplyScreen()))),
                      if (bars.isNotEmpty) ...[
                        Divider(height: 1, color: B.fill),
                        row(Icons.do_not_disturb_on_outlined, 'Venue access',
                            () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyBarsScreen()))),
                      ],
                    ]);
                  },
              ),
              FutureBuilder(
                future: Api.myProfile(),
                builder: (context, snap) => snap.data?['is_admin'] == true
                    ? Column(children: [
                        Divider(height: 1, color: B.fill),
                        row(Icons.science_outlined, 'Invite testers (admin)',
                            () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TesterInvitesScreen()))),
                        Divider(height: 1, color: B.fill),
                        row(Icons.insights_outlined, 'Activity (admin)',
                            () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ActivityScreen()))),
                        Divider(height: 1, color: B.fill),
                        row(Icons.door_front_door_outlined, 'The door (admin)',
                            () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminDoorScreen()))),
                        Divider(height: 1, color: B.fill),
                        row(Icons.shield_outlined, 'Safety review (admin)',
                            () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminReviewScreen()))),
                      ])
                    : const SizedBox.shrink(),
              ),
            ]),
          ),
        ),
        if (kDatingEnabled) ...[
          const SizedBox(height: 20),
          const SectionLabel('Ouch'),
          const SizedBox(height: 10),
          Container(
            decoration: B.cardBox(),
            child: FutureBuilder(
              future: Api.myProfile(),
              builder: (context, snap) => _DatingSwitch(initial: snap.data?['dating_on'] == true, key: ValueKey(snap.data?['dating_on'])),
            ),
          ),
        ],
        const SizedBox(height: 10),
        Container(
          decoration: B.cardBox(),
          child: FutureBuilder(
            future: Api.myProfile(),
            builder: (context, snap) => _TravellerSwitch(
              initial: snap.data?['traveler_messages'] != false,
              key: ValueKey('tm${snap.data?['traveler_messages']}'),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          decoration: B.cardBox(),
          child: FutureBuilder(
            future: Api.myProfile(),
            builder: (context, snap) => _ProfileSwitch(
              key: ValueKey('rm${snap.data?['room_meets']}'),
              field: 'room_meets',
              initial: snap.data?['room_meets'] != false,
              title: 'Same-room heads-ups',
              on: 'When another member checks in where you are, you both get a heads-up (age and interests only).',
              off: 'Off: no heads-ups, and nobody gets one about you.',
            ),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          decoration: B.cardBox(),
          child: FutureBuilder(
            future: Api.myProfile(),
            builder: (context, snap) => _ProfileSwitch(
              key: ValueKey('fn${snap.data?['friend_nudges']}'),
              field: 'friend_nudges',
              initial: snap.data?['friend_nudges'] != false,
              title: 'Friend nudges',
              on: 'Now and then, a heads-up when there\'s something on that you and a friend would both be into.',
              off: 'Off: no friend nudges for you, and none to your friends about you.',
            ),
          ),
        ),
        const SizedBox(height: 20),
        const SectionLabel('Appearance'),
        const SizedBox(height: 10),
        ValueListenableBuilder<ThemeMode>(
          valueListenable: B.mode,
          builder: (context, mode, _) => Segmented(
            options: const ['Phone setting', 'Light', 'Dark'],
            index: const [ThemeMode.system, ThemeMode.light, ThemeMode.dark].indexOf(mode),
            onChanged: (i) => B.setMode(const [ThemeMode.system, ThemeMode.light, ThemeMode.dark][i]),
          ),
        ),
        const SizedBox(height: 12),
        // Premium: the accent finish
        FutureBuilder(
          future: MembershipApi.mine(),
          builder: (context, snap) {
            final premium = snap.data?['premium'] == true;
            return Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              for (final e in B.palettes.entries)
                PillChip(
                  label: e.value,
                  selected: B.palette.value == e.key,
                  onTap: () {
                    if (premium || e.key == 'brass') {
                      B.setPalette(e.key);
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Themes come with Premium.')));
                    }
                  },
                ),
              if (!premium) Text('Themes come with Premium', style: TextStyle(color: B.muted, fontSize: 12)),
            ]);
          },
        ),
        const SizedBox(height: 10),
        Container(
          decoration: B.cardBox(),
          child: ValueListenableBuilder<bool>(
            valueListenable: B.introEnabled,
            builder: (context, on, _) => SwitchListTile(
              value: on,
              title: const Text('Opening'),
              subtitle: Text(on ? 'The logo builds itself once per visit when you open Based.' : 'Off: straight to your feed when you open the app.'),
              onChanged: B.setIntroEnabled,
            ),
          ),
        ),
        const SizedBox(height: 20),
        const SectionLabel('Account'),
        const SizedBox(height: 10),
        Container(
          decoration: B.cardBox(),
          clipBehavior: Clip.antiAlias,
          child: Material(
            color: B.card,
            child: Column(children: [
              row(Icons.refresh, 'Refresh account status', onStatusChanged),
              Divider(height: 1, color: B.fill),
              row(Icons.logout, 'Sign out', Push.signOut, color: B.urgent),
              Divider(height: 1, color: B.fill),
              row(Icons.delete_forever_outlined, 'Delete account', () => _confirmDelete(context), color: B.urgent),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Your engagement score is never shown, to you or anyone. Premium never changes who sees you or how you rank: everything that helps you meet people is free.',
          style: TextStyle(color: B.muted, fontSize: 13, height: 1.5),
        ),
      ],
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete your account?'),
        content: const Text(
            'This permanently deletes your profile, photos, matches and messages. It can\'t be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Delete', style: TextStyle(color: B.urgent, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await Api.deleteAccount();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not delete your account. Please try again.')),
        );
      }
    }
  }
}


/// Traveller messages: premium members visiting a city inside your range can say hi. Off = nobody can.
class _TravellerSwitch extends StatefulWidget {
  const _TravellerSwitch({super.key, required this.initial});
  final bool initial;
  @override
  State<_TravellerSwitch> createState() => _TravellerSwitchState();
}

class _TravellerSwitchState extends State<_TravellerSwitch> {
  late bool _on = widget.initial;
  @override
  Widget build(BuildContext context) => SwitchListTile(
        value: _on,
        title: const Text('Traveller messages'),
        subtitle: Text(_on
            ? 'Members visiting somewhere inside your feed distance can say hi before they arrive.'
            : 'Off: travellers can\'t find or message you.'),
        onChanged: (v) async {
          setState(() => _on = v);
          try {
            await Api.updateProfile({'traveler_messages': v});
          } catch (_) {
            if (mounted) setState(() => _on = !v);
          }
        },
      );
}

/// A simple on/off profile setting.
class _ProfileSwitch extends StatefulWidget {
  const _ProfileSwitch({super.key, required this.field, required this.initial, required this.title, required this.on, required this.off});
  final String field;
  final bool initial;
  final String title;
  final String on;
  final String off;
  @override
  State<_ProfileSwitch> createState() => _ProfileSwitchState();
}

class _ProfileSwitchState extends State<_ProfileSwitch> {
  late bool _v = widget.initial;
  @override
  Widget build(BuildContext context) => SwitchListTile(
        value: _v,
        title: Text(widget.title),
        subtitle: Text(_v ? widget.on : widget.off),
        onChanged: (v) async {
          setState(() => _v = v);
          try {
            await Api.updateProfile({widget.field: v});
          } catch (_) {
            if (mounted) setState(() => _v = !v);
          }
        },
      );
}

class _DatingSwitch extends StatefulWidget {
  const _DatingSwitch({super.key, required this.initial});
  final bool initial;
  @override
  State<_DatingSwitch> createState() => _DatingSwitchState();
}

class _DatingSwitchState extends State<_DatingSwitch> {
  late bool _on = widget.initial;
  @override
  Widget build(BuildContext context) => SwitchListTile(
        value: _on,
        title: const Text('Ouch (dating)'),
        subtitle: Text(_on
            ? 'On. You see people who might interest you, and only others with Ouch on can see you there.'
            : 'Off. You\'re just a member: your herd, friends and plans.'),
        onChanged: (v) async {
          setState(() => _on = v);
          try {
            await Api.setDating(v);
          } catch (_) {
            if (mounted) setState(() => _on = !v);
          }
        },
      );
}
