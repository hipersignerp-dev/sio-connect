import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';

import '../prayer_alarms.dart';
import '../theme.dart';
import '../widgets.dart';

/// Settings › Prayer reminder sounds: the sound at azan time, the sound for the reminders after,
/// an uploaded sound, test rings, and the list of reminders the phone has set.
class PrayerSoundScreen extends StatefulWidget {
  const PrayerSoundScreen({super.key});

  @override
  State<PrayerSoundScreen> createState() => _PrayerSoundScreenState();
}

class _PrayerSoundScreenState extends State<PrayerSoundScreen> {
  String _sound = 'azan';
  String _soundAfter = 'ayah';
  String? _custom;
  bool _batteryFree = true;
  final _player = AudioPlayer();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final snd = await PrayerAlarms.sound();
    final after = await PrayerAlarms.soundAfter();
    final custom = await PrayerAlarms.customName();
    final bf = await PrayerAlarms.batteryFree();
    if (mounted) {
      setState(() {
        _sound = snd;
        _soundAfter = after;
        _custom = custom;
        _batteryFree = bf;
      });
    }
  }

  Future<void> _preview(String v) async {
    if (v == 'default') return;
    try {
      if (v == 'custom') {
        final path = await PrayerAlarms.customPath();
        if (path == null) return;
        await _player.setFilePath(path);
      } else {
        await _player.setAsset('assets/sounds/prayer_$v.ogg');
      }
      await _player.play();
    } catch (_) {}
  }

  Widget _picker(String value, void Function(String) pick) => RadioGroup<String>(
    groupValue: value,
    onChanged: (v) {
      if (v == null) return;
      pick(v);
      _preview(v);
    },
    child: Column(
      children: [
        for (final e in PrayerAlarms.sounds.entries)
          RadioListTile<String>(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: e.key,
            title: Text(e.value),
            subtitle: e.key == 'ayah'
                ? const Text(
                    'كُلُّ نَفْسٍ ذَائِقَةُ الْمَوْتِ ۖ ثُمَّ إِلَيْنَا تُرْجَعُونَ\nEvery soul will taste death, then to Us you will return · Mishary Alafasy',
                  )
                : null,
          ),
        if (_custom != null)
          RadioListTile<String>(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: 'custom',
            title: Text(_custom!),
            subtitle: const Text('Your uploaded sound · plays in full, at alarm volume'),
          ),
      ],
    ),
  );

  /// Rings a test reminder; if Android refuses it, says why instead of doing nothing.
  Future<bool> _test(BuildContext context, {bool after = false, Duration? delay}) async {
    try {
      await _player.stop();
      await PrayerAlarms.test(after: after, delay: delay);
      return true;
    } catch (e) {
      if (context.mounted) toast(context, 'Couldn’t ring the test: $e');
      return false;
    }
  }

  Widget _title(String t) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: Text(t, style: TextStyle(fontWeight: FontWeight.w800, color: SioColors.ink, fontSize: 15)),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Prayer reminder sounds')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
      children: [
        _title('At azan time'),
        _picker(_sound, (v) {
          setState(() => _sound = v);
          PrayerAlarms.save(sound: v);
        }),
        _title('Reminders after the azan (e.g. 15 min)'),
        _picker(_soundAfter, (v) {
          setState(() => _soundAfter = v);
          PrayerAlarms.save(soundAfter: v);
        }),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: () async {
            try {
              await _player.stop();
              final name = await PrayerAlarms.pickCustom();
              if (name == null) return;
              await _load();
              if (context.mounted) toast(context, '“$name” added. Pick it above.');
            } catch (e) {
              if (context.mounted) toast(context, '$e'.replaceFirst('Exception: ', ''));
            }
          },
          icon: const Icon(Icons.upload_file),
          label: Text(_custom == null ? 'Upload your own sound' : 'Upload a different sound'),
        ),
        _title('Test'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            OutlinedButton.icon(
              onPressed: () => _test(context),
              icon: const Icon(Icons.notifications_outlined),
              label: const Text('Azan time'),
            ),
            OutlinedButton.icon(
              onPressed: () => _test(context, after: true),
              icon: const Icon(Icons.notifications_outlined),
              label: const Text('15 min after'),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                if (await _test(context, after: true, delay: const Duration(seconds: 10)) && context.mounted) {
                  toast(context, 'Lock your phone now. It will ring in 10 seconds 🔒');
                }
              },
              icon: const Icon(Icons.lock_clock),
              label: const Text('On lock screen (10 s)'),
            ),
          ],
        ),
        const SetRemindersList(),
        if (_batteryFree)
          TextButton.icon(
            onPressed: PrayerAlarms.openAutostart,
            icon: const Icon(Icons.help_outline, size: 18),
            label: const Text('Not ringing when the app is closed? Turn on Auto-start'),
          ),
      ],
    ),
  );
}

/// "Reminders set": the next ones the phone will actually ring, so anyone can check nothing is missing.
class SetRemindersList extends StatefulWidget {
  const SetRemindersList({super.key});
  @override
  State<SetRemindersList> createState() => SetRemindersListState();
}

class SetRemindersListState extends State<SetRemindersList> {
  List<(DateTime, String, int)>? _list;
  bool _open = false;

  Future<void> _load() async {
    final l = await PrayerAlarms.pending();
    if (mounted) setState(() => _list = l);
  }

  String _hm(DateTime t) {
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return '$h:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'AM' : 'PM'}';
  }

  @override
  Widget build(BuildContext context) {
    final l = _list ?? const [];
    final soon = l.where((e) => e.$1.difference(DateTime.now()).inHours < 24).toList();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextButton.icon(
            onPressed: () {
              setState(() => _open = !_open);
              if (_open) _load();
            },
            icon: Icon(_open ? Icons.expand_less_rounded : Icons.alarm_on_rounded, size: 18),
            label: Text(_open ? 'Hide the reminders that are set' : 'See the reminders that are set'),
          ),
          if (_open && _list != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              decoration: BoxDecoration(color: SioColors.card, borderRadius: BorderRadius.circular(14)),
              child: soon.isEmpty
                  ? Text('No reminders are set for the next 24 hours.', style: TextStyle(color: SioColors.danger))
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Next 24 hours · ${l.length} set this week', style: TextStyle(color: SioColors.textSecondary, fontSize: 12.5)),
                        const SizedBox(height: 6),
                        for (final (t, prayer, o) in soon)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              children: [
                                SizedBox(width: 78, child: Text(_hm(t), style: TextStyle(fontWeight: FontWeight.w700, color: SioColors.text))),
                                Expanded(
                                  child: Text(
                                    o == 0 ? '$prayer · azan' : (o > 0 ? '$prayer · $o min after' : '$prayer · ${-o} min before'),
                                    style: TextStyle(color: SioColors.text),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
            ),
        ],
      ),
    );
  }
}
