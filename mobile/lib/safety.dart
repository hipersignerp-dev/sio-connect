import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'theme.dart';
import 'widgets.dart';

// Report and block: anyone can report a post, photo, board post or person to the area admins, and block a person
// (their posts, board posts and photos are hidden both ways, and they can't send friend requests or nudges).
// Admins handle reports in "Reported content".

const _reasons = [
  'Inappropriate or offensive',
  'Bullying or harassment',
  'Nudity or sexual content',
  'Violence',
  'Spam or fake',
  'Something else',
];

Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Map<String, dynamic>> _list(dynamic v) => v is List ? [for (final x in v) _map(x)] : [];

/// kind: Post / Photo / Board post / Member. what: shown in the title ("this post").
Future<void> reportContent(BuildContext context, {required String kind, required String target, String? what}) async {
  var reason = _reasons.first;
  final details = TextEditingController();
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Report ${what ?? 'this'}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(
                'Only the area admins see reports. The person won’t know who reported.',
                style: TextStyle(color: SioColors.textSecondary),
              ),
              const SizedBox(height: 8),
              RadioGroup<String>(
                groupValue: reason,
                onChanged: (v) => set(() => reason = v ?? reason),
                child: Column(
                  children: [
                    for (final r in _reasons)
                      RadioListTile<String>(contentPadding: EdgeInsets.zero, dense: true, value: r, title: Text(r)),
                  ],
                ),
              ),
              TextField(
                controller: details,
                maxLines: 3,
                maxLength: 500,
                decoration: const InputDecoration(labelText: 'Anything else? (optional)'),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: SioColors.red),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Send report'),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  if (ok != true || !context.mounted) return;
  await run(
    context,
    () => Api.call('${Api.m}report_content', {
      'kind': kind,
      'target': target,
      'reason': reason,
      'details': details.text.trim(),
    }),
    done: 'Thanks. The area admins will look at it.',
  );
}

/// Asks first, then blocks. True when blocked.
Future<bool> blockPerson(BuildContext context, String member, String name) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Block $name?'),
      content: const Text(
        'You won’t see each other’s posts, board posts or photos, and they can’t send you friend requests or nudges. '
        'You’ll stop being friends. They aren’t told. You can unblock them in More → Blocked people.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: SioColors.red),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Block'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return false;
  return run(context, () => Api.call('${Api.m}block_member', {'member': member, 'block': 1}), done: '$name is blocked');
}

Future<bool> unblockPerson(BuildContext context, String member, String name) =>
    run(context, () => Api.call('${Api.m}block_member', {'member': member, 'block': 0}), done: '$name is unblocked');

/// Report / block menu for someone's profile.
class PersonSafetyMenu extends StatelessWidget {
  const PersonSafetyMenu({super.key, required this.member, required this.name, required this.blocked});
  final String member;
  final String name;
  final bool blocked;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: 'More',
    onSelected: (v) async {
      if (v == 'report') {
        await reportContent(context, kind: 'Member', target: member, what: name);
      } else if (v == 'block') {
        if (await blockPerson(context, member, name) && context.mounted) Navigator.of(context).maybePop();
      } else if (v == 'unblock') {
        if (await unblockPerson(context, member, name) && context.mounted) Navigator.of(context).maybePop();
      }
    },
    itemBuilder: (_) => [
      const PopupMenuItem(
        value: 'report',
        child: ListTile(leading: Icon(Icons.flag_outlined), title: Text('Report'), contentPadding: EdgeInsets.zero),
      ),
      PopupMenuItem(
        value: blocked ? 'unblock' : 'block',
        child: ListTile(
          leading: Icon(blocked ? Icons.lock_open_outlined : Icons.block, color: blocked ? null : SioColors.red),
          title: Text(blocked ? 'Unblock' : 'Block'),
          contentPadding: EdgeInsets.zero,
        ),
      ),
    ],
  );
}

/// More → Blocked people.
class BlockedPeopleScreen extends StatefulWidget {
  const BlockedPeopleScreen({super.key});
  @override
  State<BlockedPeopleScreen> createState() => _BlockedPeopleScreenState();
}

class _BlockedPeopleScreenState extends State<BlockedPeopleScreen> {
  int _v = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Blocked people')),
    body: Loader<List<Map<String, dynamic>>>(
      key: ValueKey(_v),
      load: () async => _list(await Api.call('${Api.m}my_blocks')),
      builder: (context, rows) => [
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'You haven’t blocked anyone. To block someone, open their profile and tap ⋮.',
              textAlign: TextAlign.center,
              style: TextStyle(color: SioColors.textSecondary),
            ),
          ),
        for (final p in rows)
          ListTile(
            leading: Avatar('${p['full_name'] ?? ''}', radius: 20, light: true, photo: p['photo']),
            title: Text('${p['full_name'] ?? ''}'),
            subtitle: Text('${p['unit'] ?? ''}'),
            trailing: OutlinedButton(
              onPressed: () async {
                if (await unblockPerson(context, '${p['member']}', '${p['full_name'] ?? ''}')) setState(() => _v++);
              },
              child: const Text('Unblock'),
            ),
          ),
      ],
    ),
  );
}

/// More → Reported content (SIO admins and area leaders): look, then remove it or keep it.
class ReportsInboxScreen extends StatefulWidget {
  const ReportsInboxScreen({super.key});
  @override
  State<ReportsInboxScreen> createState() => _ReportsInboxScreenState();
}

class _ReportsInboxScreenState extends State<ReportsInboxScreen> {
  String _status = 'Open';
  int _v = 0;

  Future<void> _act(Map<String, dynamic> r, String action) async {
    final ok = await run(
      context,
      () => Api.call('${Api.m}reports_inbox', {'report': r['name'], 'action': action}),
      done: action == 'remove' ? 'Removed' : 'Kept',
    );
    if (ok) setState(() => _v++);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Reported content')),
    body: Loader<Map<String, dynamic>>(
      key: ValueKey('$_status$_v'),
      load: () async => _map(await Api.call('${Api.m}reports_inbox', {'status': _status})),
      builder: (context, b) {
        final rows = _list(b['rows']);
        final counts = _map(b['counts']);
        return [
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [
              for (final s in ['Open', 'Removed', 'No action'])
                ButtonSegment(value: s, label: Text('$s (${counts[s] ?? 0})')),
            ],
            selected: {_status},
            onSelectionChanged: (v) => setState(() => _status = v.first),
          ),
          const SizedBox(height: 12),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Nothing here.', textAlign: TextAlign.center, style: TextStyle(color: SioColors.textSecondary)),
            ),
          for (final r in rows)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${r['kind']} · ${r['reason']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    if (r['target_name'] != null) Text('About: ${r['target_name']}'),
                    Text(
                      'Reported by ${r['reporter_name'] ?? ''} · ${'${r['creation'] ?? ''}'.split(' ').first}',
                      style: TextStyle(color: SioColors.textSecondary, fontSize: 12.5),
                    ),
                    if ('${r['preview'] ?? ''}'.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text('“${r['preview']}”', style: TextStyle(color: SioColors.text)),
                    ],
                    if (r['photo_url'] != null) ...[
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.network('${Api.baseUrl}${r['photo_url']}', height: 160, fit: BoxFit.cover),
                      ),
                    ],
                    if ('${r['details'] ?? ''}'.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text('Note: ${r['details']}', style: TextStyle(color: SioColors.textSecondary)),
                    ],
                    if (_status == 'Open') ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          if (r['kind'] != 'Member')
                            FilledButton(
                              style: FilledButton.styleFrom(backgroundColor: SioColors.red),
                              onPressed: () => _act(r, 'remove'),
                              child: const Text('Remove it'),
                            ),
                          if (r['kind'] != 'Member') const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: () => _act(r, 'keep'),
                            child: Text(r['kind'] == 'Member' ? 'Done' : 'Keep it'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ];
      },
    ),
  );
}
