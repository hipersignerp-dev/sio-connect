import 'dart:async';

import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';

import '../home_widget_sync.dart';
import '../prayer.dart';
import '../prayer_alarms.dart';
import '../theme.dart';
import '../widgets.dart';
import 'qibla_screen.dart';

// The Prayer tab: the next prayer with a countdown, today's five times (tap the bell to turn a prayer's reminders
// on or off), the Qibla, and the reminder settings: when (at azan, before, after) and which sound.

class PrayerTab extends StatefulWidget {
  const PrayerTab({super.key});

  @override
  State<PrayerTab> createState() => _PrayerTabState();
}

class _PrayerTabState extends State<PrayerTab> {
  PrayerTimes? _p;
  Set<String> _on = {};
  List<int> _offs = [];
  String _sound = 'azan';
  String _soundAfter = 'ayah';
  bool _enabled = true;
  bool _exact = true;
  bool _batteryFree = true;
  bool _fullScreen = true;
  String _brand = '';
  late final AppLifecycleListener _life;
  String? _custom; // name of the uploaded sound
  Timer? _tick;
  final _player = AudioPlayer();

  @override
  void initState() {
    super.initState();
    _load();
    // coming back from the phone's settings: check again
    _life = AppLifecycleListener(
      onResume: () async {
        await _load();
        await PrayerAlarms.schedule();
      },
    );
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  bool _locating = false;

  /// Tap the place: ask for location again (or open Settings), then fresh times and reminders for here.
  Future<void> _useMyLocation() async {
    setState(() => _locating = true);
    final p = await PrayerTimes.useMyLocation();
    if (!mounted) return;
    setState(() {
      _locating = false;
      if (p != null) _p = p;
    });
    if (p != null) {
      HomeWidgetSync.prayers(p.times);
      await PrayerAlarms.schedule();
      if (mounted && p.isFallback) {
        toast(context, 'Couldn’t find your location just now. Check that location is on and allowed, then tap again.');
      } else if (mounted) {
        toast(context, 'Prayer times for ${p.place} 📍');
      }
    }
  }

  Future<void> _load() async {
    final p = await PrayerTimes.load();
    if (p != null) HomeWidgetSync.prayers(p.times);
    final on = await PrayerAlarms.prayersOn();
    final offs = await PrayerAlarms.offsets();
    final snd = await PrayerAlarms.sound();
    final sndAfter = await PrayerAlarms.soundAfter();
    final en = await PrayerAlarms.enabled();
    final ex = await PrayerAlarms.exactAllowed();
    final bf = await PrayerAlarms.batteryFree();
    final fs = await PrayerAlarms.fullScreenAllowed();
    final brand = await PrayerAlarms.brand();
    final custom = await PrayerAlarms.customName();
    if (mounted) {
      setState(() {
        _p = p;
        _on = on;
        _offs = offs;
        _sound = snd;
        _soundAfter = sndAfter;
        _enabled = en;
        _exact = ex;
        _batteryFree = bf;
        _fullScreen = fs;
        _brand = brand;
        _custom = custom;
      });
    }
  }

  /// Many phones stop alarms of closed apps to save battery. Two switches fix it.
  Widget _batteryCard() {
    final auto = ['xiaomi', 'redmi', 'poco', 'oppo', 'realme', 'oneplus', 'vivo', 'iqoo', 'huawei', 'honor'].any(_brand.contains);
    return Card(
      color: SioColors.warningBg,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.battery_alert, color: SioColors.warning),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Let reminders ring when the app is closed',
                    style: TextStyle(fontWeight: FontWeight.w800, color: SioColors.ink),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Your phone stops SIO Connect in the background to save battery, so the azan can’t ring. '
              'Open Battery and choose “Unrestricted” (or “Allow background activity”).'
              '${auto ? ' Then turn on Auto-start for SIO Connect.' : ''}',
              style: TextStyle(color: SioColors.text, fontSize: 13.5),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                FilledButton.icon(
                  onPressed: PrayerAlarms.openBattery,
                  icon: const Icon(Icons.battery_charging_full),
                  label: const Text('Open Battery'),
                ),
                if (auto)
                  OutlinedButton.icon(
                    onPressed: PrayerAlarms.openAutostart,
                    icon: const Icon(Icons.restart_alt),
                    label: const Text('Auto-start'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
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

  Widget _soundPicker(String value, void Function(String) pick) => RadioGroup<String>(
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

  @override
  void dispose() {
    _tick?.cancel();
    _life.dispose();
    _player.dispose();
    super.dispose();
  }

  String _hm(DateTime t) {
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return '$h:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'AM' : 'PM'}';
  }

  Future<void> _addCustom() async {
    var mins = 10;
    var after = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Add a reminder'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Before')),
                  ButtonSegment(value: true, label: Text('After')),
                ],
                selected: {after},
                onSelectionChanged: (v) => set(() => after = v.first),
              ),
              const SizedBox(height: 12),
              Text('$mins minutes ${after ? 'after' : 'before'} azan', style: const TextStyle(fontWeight: FontWeight.w800)),
              Slider(value: mins.toDouble(), min: 1, max: 60, divisions: 59, onChanged: (v) => set(() => mins = v.round())),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
          ],
        ),
      ),
    );
    if (ok == true) {
      final o = after ? mins : -mins;
      setState(() => _offs = {..._offs, o}.toList()..sort());
      await PrayerAlarms.save(offsets: _offs);
    }
  }

  Future<void> _toggleOffset(int o) async {
    HapticFeedback.selectionClick();
    final next = _offs.contains(o) ? (_offs.toList()..remove(o)) : ([..._offs, o]..sort());
    setState(() => _offs = next);
    await PrayerAlarms.save(offsets: next);
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    final next = p?.next;
    final left = next?.value.difference(DateTime.now());
    final presets = {-10, -5, 0, 15, 30, ..._offs}.toList()..sort();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Prayer', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          TextButton.icon(
            onPressed: () => push(context, const QiblaScreen()),
            icon: const Icon(Icons.explore_outlined),
            label: const Text('Qibla'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
          children: [
            if (p == null)
              const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              Container(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFF7FBFF), Color(0xFFDDEEFC)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0xFFCFE5FA), width: 1.5),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'NEXT PRAYER',
                            style: TextStyle(
                              color: Color(0xFF2F7BC4),
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.5,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${next!.key} · ${PrayerTimes.ml[next.key]}',
                            style: const TextStyle(color: Color(0xFF0E3F70), fontWeight: FontWeight.w900, fontSize: 24),
                          ),
                          Text(
                            '${_hm(next.value)} · in ${left!.inHours > 0 ? '${left.inHours}h ' : ''}${left.inMinutes % 60}m',
                            style: const TextStyle(color: Color(0xFF1A62A8), fontWeight: FontWeight.w700, fontSize: 16),
                          ),
                          const SizedBox(height: 6),
                          InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: _locating ? null : _useMyLocation,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    p.isFallback ? Icons.location_off_outlined : Icons.place_outlined,
                                    size: 16,
                                    color: const Color(0xFF6B8299),
                                  ),
                                  const SizedBox(width: 3),
                                  Flexible(
                                    child: Text(
                                      _locating ? 'Finding you…' : p.place,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(color: Color(0xFF4A6178), fontSize: 13, fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                  if (p.isFallback && !_locating) ...[
                                    const SizedBox(width: 8),
                                    const Text(
                                      'Use my location',
                                      style: TextStyle(color: Color(0xFF1A62A8), fontSize: 13, fontWeight: FontWeight.w800),
                                    ),
                                  ] else if (!_locating) ...[
                                    const SizedBox(width: 4),
                                    const Icon(Icons.refresh_rounded, size: 15, color: Color(0xFF6B8299)),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Text('🕌', style: TextStyle(fontSize: 56)),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              for (final n in PrayerTimes.names)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
                  decoration: BoxDecoration(
                    color: n == next.key
                        ? SioColors.blue.withValues(alpha: 0.12)
                        : (SioColors.dark ? SioColors.card : const Color(0xFFF1F7FD)),
                    borderRadius: BorderRadius.circular(16),
                    border: n == next.key ? Border.all(color: SioColors.blue.withValues(alpha: 0.5)) : null,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: n,
                                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: SioColors.ink),
                              ),
                              TextSpan(
                                text: '  ${PrayerTimes.ml[n]}',
                                style: TextStyle(color: SioColors.textSecondary, fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Text(
                        _hm(p.times[n]!),
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: SioColors.ink),
                      ),
                      IconButton(
                        tooltip: _on.contains(n) ? 'Reminders on for $n' : 'Reminders off for $n',
                        icon: Icon(
                          _on.contains(n) && _enabled ? Icons.notifications_active : Icons.notifications_off_outlined,
                          color: _on.contains(n) && _enabled ? SioColors.blue : SioColors.textSecondary,
                        ),
                        onPressed: () async {
                          HapticFeedback.selectionClick();
                          final on = {..._on};
                          on.contains(n) ? on.remove(n) : on.add(n);
                          setState(() => _on = on);
                          await PrayerAlarms.save(on: on);
                          if (context.mounted) toast(context, on.contains(n) ? '$n reminders on' : '$n reminders off');
                        },
                      ),
                    ],
                  ),
                ),
            ],
            const SizedBox(height: 10),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Prayer reminders', style: TextStyle(fontWeight: FontWeight.w800)),
              subtitle: const Text('Times update by themselves every day'),
              value: _enabled,
              onChanged: (v) async {
                setState(() => _enabled = v);
                await PrayerAlarms.save(enabled: v);
              },
            ),
            if (_enabled) ...[
              if (!_exact)
                Card(
                  color: SioColors.warningBg,
                  child: ListTile(
                    leading: Icon(Icons.alarm, color: SioColors.warning),
                    title: const Text('Allow exact reminders'),
                    subtitle: const Text('So reminders ring at the exact minute, not a few minutes late'),
                    onTap: () async {
                      await PrayerAlarms.askExact();
                      await _load();
                      await PrayerAlarms.schedule();
                    },
                  ),
                ),
              if (!_fullScreen)
                Card(
                  color: SioColors.warningBg,
                  child: ListTile(
                    leading: Icon(Icons.fullscreen, color: SioColors.warning),
                    title: const Text('Allow full-screen reminders'),
                    subtitle: const Text('So the reminder after azan opens on the lock screen like an alarm. Tap, then turn it on.'),
                    onTap: PrayerAlarms.openFullScreenSettings,
                  ),
                ),
              if (!_batteryFree) _batteryCard(),
              const SizedBox(height: 6),
              Text(
                'Remind me',
                style: TextStyle(fontWeight: FontWeight.w800, color: SioColors.ink),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final o in presets)
                    FilterChip(
                      label: Text(PrayerAlarms.offsetLabel(o)),
                      selected: _offs.contains(o),
                      onSelected: (_) => _toggleOffset(o),
                    ),
                  ActionChip(avatar: const Icon(Icons.add, size: 18), label: const Text('Other time'), onPressed: _addCustom),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Reminders after the azan are skipped for Maghrib.',
                style: TextStyle(color: SioColors.textSecondary, fontSize: 12.5),
              ),
              const SizedBox(height: 16),
              Text(
                'Sound at azan time',
                style: TextStyle(fontWeight: FontWeight.w800, color: SioColors.ink),
              ),
              _soundPicker(_sound, (v) {
                setState(() => _sound = v);
                PrayerAlarms.save(sound: v);
              }),
              const SizedBox(height: 8),
              Text(
                'Sound for the other reminders (e.g. 15 min after)',
                style: TextStyle(fontWeight: FontWeight.w800, color: SioColors.ink),
              ),
              _soundPicker(_soundAfter, (v) {
                setState(() => _soundAfter = v);
                PrayerAlarms.save(soundAfter: v);
              }),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: OutlinedButton.icon(
                  onPressed: () async {
                    try {
                      _player.stop();
                      final name = await PrayerAlarms.pickCustom();
                      if (name == null) return;
                      await _load();
                      if (context.mounted) toast(context, '“$name” will play at azan time');
                    } catch (e) {
                      if (context.mounted) toast(context, '$e'.replaceFirst('Exception: ', ''));
                    }
                  },
                  icon: const Icon(Icons.upload_file),
                  label: Text(_custom == null ? 'Upload a sound (e.g. an azan)' : 'Upload a different sound'),
                ),
              ),
              Text(
                'Download an azan or any sound you like to your phone, then upload it here.',
                style: TextStyle(color: SioColors.textSecondary, fontSize: 12.5),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => PrayerAlarms.test(),
                      icon: const Icon(Icons.notifications_outlined),
                      label: const Text('Test: azan time'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => PrayerAlarms.test(after: true),
                      icon: const Icon(Icons.notifications_outlined),
                      label: const Text('Test: 15 min after'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await PrayerAlarms.test(after: true, delay: const Duration(seconds: 10));
                        if (context.mounted) toast(context, 'Lock your phone now. It will ring in 10 seconds 🔒');
                      },
                      icon: const Icon(Icons.lock_clock),
                      label: const Text('Test on lock screen (10 s)'),
                    ),
                  ],
                ),
              ),
              const _SetReminders(),
              if (_batteryFree)
                TextButton.icon(
                  onPressed: PrayerAlarms.openAutostart,
                  icon: const Icon(Icons.help_outline, size: 18),
                  label: const Text('Not ringing when the app is closed? Turn on Auto-start'),
                ),
            ],
          ],
        ),
      ),
    );
  }
}


/// "Reminders set": the next ones the phone will actually ring, so anyone can check nothing is missing.
class _SetReminders extends StatefulWidget {
  const _SetReminders();
  @override
  State<_SetReminders> createState() => _SetRemindersState();
}

class _SetRemindersState extends State<_SetReminders> {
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
