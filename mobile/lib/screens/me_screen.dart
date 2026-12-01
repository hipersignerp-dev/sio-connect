
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../app_state.dart';
import '../fx.dart';
import '../noor.dart';
import '../safety.dart';
import '../theme.dart';
import '../widgets.dart';
import 'card_screens.dart';
import 'more_screen.dart';

// A person's page, kept simple: who they are, their sprout and streak. Mine adds edit, SIO card and settings.

Map<String, dynamic> _m(dynamic v) => Map<String, dynamic>.from((v ?? {}) as Map);
int _i(dynamic v) => numOf(v).toInt();

/// Their sprout as it is today: watered (happy), still waiting, or dried up.
NoorMood moodOf(Map<String, dynamic> reading) {
  final cur = _i(reading['current']);
  if (reading['today'] == true) return NoorMood.happy;
  if (cur == 0) return NoorMood.out;
  return noorMood(readToday: false, streak: cur, missedYesterday: false);
}

class MeScreen extends StatelessWidget {
  const MeScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('My page', style: TextStyle(fontWeight: FontWeight.w800)),
      actions: [
        IconButton(
          tooltip: 'Settings and more',
          icon: const Icon(Icons.settings_outlined),
          onPressed: () => push(context, const MoreScreen()),
        ),
      ],
    ),
    body: Loader<Map<String, dynamic>>(
      cacheKey: 'profile_me',
      load: () async {
        final p = _m(await Api.call('${Api.m}profile'));
        try {
          final j = _m(await Api.call('${Api.m}journey'));
          p['_pots'] = _i(_m(j['series'])['pots_unlocked']);
          if (j['pot'] != null) Noor.myPot = '${j['pot']}';
        } catch (_) {}
        return p;
      },
      builder: (context, p) => [
        _Who(p: p),
        const SizedBox(height: 16),
        _SproutCard(p: p, mine: true),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => push(context, const ProfileScreen()),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit profile'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: () => push(context, const MemberCardScreen()),
                icon: const Icon(Icons.qr_code_2),
                label: const Text('My SIO card'),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class PersonView extends StatelessWidget {
  const PersonView({super.key, this.member, this.username});
  final String? member;
  final String? username;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Profile', style: TextStyle(fontWeight: FontWeight.w800)),
    ),
    body: Loader<Map<String, dynamic>>(
      cacheKey: 'profile_${member ?? username}',
      load: () async => _m(await Api.call('${Api.m}profile', {'member': ?member, 'username': ?username})),
      builder: (context, p) {
        final st = '${_m(p['friend'])['state']}';
        final mobile = '${p['mobile'] ?? ''}';
        final blocked = '${p['blocked']}' == '1';
        return [
          if (st != 'self')
            Align(
              alignment: Alignment.centerRight,
              child: PersonSafetyMenu(member: '${p['member']}', name: '${p['full_name'] ?? ''}', blocked: blocked),
            ),
          if (blocked)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: SioColors.dangerBg, borderRadius: BorderRadius.circular(12)),
              child: Text('You blocked this person. Tap ⋮ to unblock.', style: TextStyle(color: SioColors.danger)),
            ),
          _Who(p: p),
          const SizedBox(height: 16),
          if (p['hide_games'] != 1 && p['reading'] != null) ...[_SproutCard(p: p), const SizedBox(height: 16)],
          Row(
            children: [
              Expanded(
                child: FriendAction(member: '${p['member']}', state: st),
              ),
              if (mobile.isNotEmpty) ...[
                const SizedBox(width: 10),
                IconButton.filledTonal(
                  tooltip: 'Call',
                  icon: const Icon(Icons.call_outlined),
                  onPressed: () => launchUrl(Uri.parse('tel:$mobile')),
                ),
              ],
            ],
          ),
        ];
      },
    ),
  );
}

class _Who extends StatelessWidget {
  const _Who({required this.p});
  final Map<String, dynamic> p;

  @override
  Widget build(BuildContext context) {
    final handle = '${p['username'] ?? ''}';
    return Column(
      children: [
        Avatar('${p['full_name'] ?? ''}', radius: 44, photo: p['photo']),
        const SizedBox(height: 10),
        Text(
          '${p['full_name'] ?? ''}',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: SioColors.ink),
        ),
        Text(
          [if (handle.isNotEmpty) '@$handle', if (p['unit'] != null) '${p['unit']}'].join(' · '),
          textAlign: TextAlign.center,
          style: TextStyle(color: SioColors.textSecondary),
        ),
        if (_i(p['friends']) > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '${_i(p['friends'])} friends',
              style: TextStyle(color: SioColors.textSecondary, fontWeight: FontWeight.w600),
            ),
          ),
      ],
    );
  }
}

class _SproutCard extends StatelessWidget {
  const _SproutCard({required this.p, this.mine = false});
  final Map<String, dynamic> p;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final r = _m(p['reading']);
    final cur = _i(r['current']);
    final today = r['today'] == true;
    Widget stat(String v, String l) => Expanded(
      child: Column(
        children: [
          Text(v, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(l, style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 12.5)),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 18, 14, 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF0E3F70), Color(0xFF1A62A8)]),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Row(children: [stat('$cur', 'day streak'), stat('${_i(r['best']) > cur ? _i(r['best']) : cur}', 'best'), stat(today ? 'Yes' : 'Not yet', 'read today')]),
          if (!today && cur == 0 && mine) ...[
            const SizedBox(height: 10),
            Text('Read today’s ayah to start again', style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 13)),
          ],
        ],
      ),
    );
  }
}

/// Add / accept / cancel / unfriend.
class FriendAction extends StatelessWidget {
  const FriendAction({super.key, required this.member, required this.state, this.compact = false});
  final String member;
  final String state;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    Future<void> act(Map<String, dynamic> a, String done) async {
      HapticFeedback.selectionClick();
      await run(context, () => Api.call('${Api.m}friend_request', {'member': member, ...a}), done: done);
      AppState.i.refreshAll();
    }

    switch (state) {
      case 'friends':
        return OutlinedButton.icon(
          onPressed: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                content: const Text('Remove this friend?'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No')),
                  FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Yes')),
                ],
              ),
            );
            if (ok == true) await act({'remove': 1}, 'Removed');
          },
          icon: const Icon(Icons.how_to_reg),
          label: const Text('Friends'),
        );
      case 'sent':
        return OutlinedButton(onPressed: () => act({'remove': 1}, 'Request cancelled'), child: const Text('Requested'));
      case 'received':
        return FilledButton(onPressed: () => act({}, 'You are now friends'), child: const Text('Accept'));
      case 'self':
        return const SizedBox.shrink();
      default:
        return FilledButton.icon(
          onPressed: () => act({}, 'Friend request sent'),
          icon: const Icon(Icons.person_add_alt_1, size: 18),
          label: Text(compact ? 'Add' : 'Add friend'),
        );
    }
  }
}

/// 👋 to a friend who hasn't watered their sprout today.
class NudgeButton extends StatelessWidget {
  const NudgeButton({super.key, required this.member});
  final String member;

  @override
  Widget build(BuildContext context) => Builder(
    builder: (bctx) => IconButton(
      tooltip: 'Nudge to read today',
      icon: const Text('👋', style: TextStyle(fontSize: 22)),
      onPressed: () async {
        HapticFeedback.mediumImpact();
        burst(bctx, emojis: const ['👋'], count: 8, power: 0.6);
        try {
          final r = _m(await Api.call('${Api.m}nudge', {'member': member}));
          if (context.mounted) toast(context, r['already'] == 1 ? 'Already nudged today' : 'Nudge sent 👋');
        } on ApiException catch (e) {
          if (context.mounted) toast(context, e.message);
        }
      },
    ),
  );
}

/// Noor's pots: one new colour from each week's chest. Tap one you've won to use it.

