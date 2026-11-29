import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../app_state.dart';
import '../home_widget_sync.dart';
import '../noor.dart';
import '../notify.dart';
import '../theme.dart';
import '../widgets.dart';
import 'me_screen.dart';
import 'social_screens.dart' show AyahReaderScreen, openAdminDashboard;

// The Today tab: the streak, today's ayah, and the path of lessons: one circle per lesson, joined by a line,
// week by week through the themed series. Read today's ayah (and answer its 2 questions) to complete today's
// circle. Calm and simple: no characters, no decorations.

Map<String, dynamic> _m(dynamic v) => Map<String, dynamic>.from((v ?? {}) as Map);
int _i(dynamic v) => numOf(v).toInt();

const _flame = Color(0xFFFF8A1F);
// SIO blues
const _deep = Color(0xFF0E3F70);
const _sio = Color(0xFF1A62A8);
const _lockEdge = Color(0xFFC3D3E4);
const _lockInk = Color(0xFF8AA3BE);

bool get _games => '${AppState.i.me['hide_games']}' != '1';

class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: SioColors.card,
    body: SafeArea(
      bottom: false,
      child: Loader<Map<String, dynamic>>(
        cacheKey: 'journey',
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 60),
        load: () async {
          final j = _m(await Api.call('${Api.m}journey'));
          final rs = _m(j['reading_streak']);
          Noor.myStreak = _i(rs['current']);
          final missed = _i(rs['current']) == 0 && _i(rs['best']) > 0;
          Notify.rememberStreak(_i(rs['current']), missed: missed, name: AppState.i.firstName, games: _games);
          if (rs['today'] == true) Notify.markReadToday(_i(rs['current']));
          HomeWidgetSync.reading(
            j['reading'] == null ? null : _m(j['reading']),
            streak: _i(rs['current']),
            readToday: rs['today'] == true,
            missed: missed,
            name: AppState.i.firstName,
            games: _games,
          );
          return j;
        },
        builder: (context, j) {
          final rs = _m(j['reading_streak']);
          Noor.myStreak = _i(rs['current']);
          return [
            _TopBar(rs: rs),
            const SizedBox(height: 14),
            _StreakCard(j: j),
            if (j['reading'] != null) ...[const SizedBox(height: 12), _TodayAyah(j: j)],
            const SizedBox(height: 22),
            _Path(j: j),
          ];
        },
      ),
    ),
  );
}

/// Greeting, date, streak and my picture (→ my page).
class _TopBar extends StatelessWidget {
  const _TopBar({required this.rs});
  final Map<String, dynamic> rs;

  @override
  Widget build(BuildContext context) {
    final streak = _i(rs['current']);
    final today = rs['today'] == true;
    final name = AppState.i.firstName;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(DateFormat('EEEE, d MMMM').format(DateTime.now()), style: TextStyle(color: SioColors.textSecondary, fontSize: 13)),
              const SizedBox(height: 2),
              Text(
                'Assalamu alaikum${name.isEmpty ? '' : ', $name'}',
                maxLines: 2,
                style: TextStyle(color: SioColors.ink, fontSize: 21, fontWeight: FontWeight.w800, height: 1.2),
              ),
            ],
          ),
        ),
        if (_games)
          Tooltip(
            message: today ? 'Read today' : 'Read today to keep your streak',
            triggerMode: TooltipTriggerMode.tap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: SioColors.background,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: SioColors.border),
              ),
              child: Row(
                children: [
                  Icon(Icons.local_fire_department_rounded, color: today ? _flame : SioColors.textSecondary, size: 20),
                  const SizedBox(width: 3),
                  Text('$streak', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: SioColors.text)),
                ],
              ),
            ),
          ),
        if (AppState.i.isLeader)
          IconButton(
            tooltip: 'Admin dashboard',
            icon: Icon(Icons.dashboard_customize_outlined, color: SioColors.blue),
            onPressed: () => openAdminDashboard(context),
          )
        else
          const SizedBox(width: 10),
        Semantics(
          button: true,
          label: 'My page',
          child: InkResponse(
            onTap: () => push(context, const MeScreen()),
            child: ListenableBuilder(
              listenable: AppState.i,
              builder: (context, _) => Avatar(AppState.i.firstName, radius: 19, photo: AppState.i.me['photo']),
            ),
          ),
        ),
      ],
    );
  }
}

/// A faint eight-point-star lattice, like Islamic tile work, behind the streak card.
class _Lattice extends CustomPainter {
  const _Lattice();
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = Colors.white.withValues(alpha: 0.07)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    const step = 46.0;
    for (var y = -step; y < s.height + step; y += step) {
      for (var x = -step; x < s.width + step; x += step) {
        final cx = x + ((y ~/ step).isOdd ? step / 2 : 0);
        for (final a in [0.0, math.pi / 4]) {
          final path = Path();
          for (var k = 0; k < 4; k++) {
            final t = a + k * math.pi / 2;
            final px = cx + 14 * math.cos(t), py = y + 14 * math.sin(t);
            k == 0 ? path.moveTo(px, py) : path.lineTo(px, py);
          }
          c.drawPath(path..close(), p);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_) => false;
}

/// The streak, the week's theme and how far through it, on SIO deep blue.
class _StreakCard extends StatelessWidget {
  const _StreakCard({required this.j});
  final Map<String, dynamic> j;

  @override
  Widget build(BuildContext context) {
    final rs = _m(j['reading_streak']);
    final streak = _i(rs['current']);
    final best = _i(rs['best']);
    final today = rs['today'] == true;
    final at = _Where(j);
    final inWeek = at.lesson - at.first + (at.readToday ? 1 : 0); // lessons done this week
    final headline = !_games
        ? (today ? 'Today’s reading is done' : 'Today’s reading is waiting')
        : streak == 0
        ? (best > 0 ? 'Start again today' : 'Start your streak today')
        : '$streak-day streak';
    final sub = today
        ? 'Done for today. See you tomorrow, in sha Allah.'
        : streak > 0
        ? 'Read today’s ayah to keep it going.'
        : 'One ayah a day. It takes two minutes.';
    return Container(
      height: 172,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [_deep, _sio]),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          const Positioned.fill(child: CustomPaint(painter: _Lattice())),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (_games) ...[
                      Icon(Icons.local_fire_department_rounded, color: today ? _flame : Colors.white54, size: 22),
                      const SizedBox(width: 6),
                    ],
                    Expanded(
                      child: Text(
                        headline,
                        style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800),
                      ),
                    ),
                    if (_games && best > streak)
                      Text('Best $best', style: TextStyle(color: Colors.white.withValues(alpha: 0.65), fontSize: 12.5)),
                  ],
                ),
                const SizedBox(height: 4),
                Text(sub, style: TextStyle(color: Colors.white.withValues(alpha: 0.78), fontSize: 13.5)),
                const Spacer(),
                Text(
                  [
                    'WEEK ${at.week.no}',
                    if (at.week.title.isNotEmpty) at.week.title.toUpperCase(),
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Color(0xFF9FCBF5), fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 1.2),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (var k = 0; k < at.week.size; k++) ...[
                      if (k > 0) const SizedBox(width: 5),
                      Expanded(
                        child: Container(
                          height: 5,
                          decoration: BoxDecoration(
                            color: k < inWeek ? Colors.white : Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(width: 10),
                    Text(
                      '$inWeek of ${at.week.size}',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Today's ayah right on the Today tab: the Arabic, the Malayalam meaning, Listen and Read.
class _TodayAyah extends StatelessWidget {
  const _TodayAyah({required this.j});
  final Map<String, dynamic> j;

  @override
  Widget build(BuildContext context) {
    final r = _m(j['reading']);
    final read = _m(j['reading_streak'])['today'] == true;
    final hadith = r['kind'] == 'Hadith';
    final ar = '${r['text_ar'] ?? ''}';
    final ml = '${r['text_ml'] ?? ''}';
    final at = _Where(j);
    final theme = at.week.title.isEmpty ? '' : '${at.week.title} · ${at.lesson - at.first + 1} of ${at.week.size}';
    Future<void> open() async {
      HapticFeedback.selectionClick();
      await push(context, AyahReaderScreen(journey: j, games: _games));
      AppState.i.refreshAll();
    }

    return Material(
      color: SioColors.background,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: open,
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: SioColors.border)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    hadith ? 'TODAY’S HADITH' : 'TODAY’S AYAH',
                    style: TextStyle(color: SioColors.blue, fontWeight: FontWeight.w800, letterSpacing: 1.3, fontSize: 11.5),
                  ),
                  const Spacer(),
                  Text('${r['reference'] ?? ''}', style: TextStyle(color: SioColors.textSecondary, fontSize: 12.5)),
                ],
              ),
              if (theme.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(theme, style: TextStyle(color: SioColors.textSecondary, fontSize: 13)),
                ),
              if (ar.isNotEmpty) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: Text(
                    ar,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    textDirection: TextDirection.rtl,
                    style: arabicStyle(color: SioColors.text, size: 24),
                  ),
                ),
              ],
              if (ml.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(ml, maxLines: 3, overflow: TextOverflow.ellipsis, style: malayalamStyle(color: SioColors.textSecondary, size: 15)),
              ],
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: read
                    ? OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                        onPressed: open,
                        icon: const Icon(Icons.check_circle_rounded),
                        label: const Text('Done today · read again'),
                      )
                    : FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: _sio,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: open,
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: const Text('Listen and reflect', style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Week {
  const _Week(this.no, this.title, this.titleMl, this.emoji, this.size);
  final int no;
  final String title;
  final String titleMl;
  final String emoji;
  final int size;
}

/// Where this person is in the series: today's lesson number (counted from their first day ever), the week
/// it belongs to and the lesson numbers that week covers. Missing a day never moves you back on the path:
/// the path counts lessons read, the streak (and Noor's size) counts days in a row.
class _Where {
  _Where(Map<String, dynamic> j) {
    final s = _m(j['series']);
    final rs = _m(j['reading_streak']);
    readToday = s.isNotEmpty ? s['read_today'] == true : rs['today'] == true;
    final weeksRaw = [for (final w in (s['weeks'] as List? ?? const [])) _m(w)];
    if (weeksRaw.isEmpty) {
      // older server: plain 7-day weeks by streak
      final streak = _i(rs['current']);
      lesson = readToday ? math.max(streak, 1) : streak + 1;
      final w = (lesson - 1) ~/ 7;
      week = _Week(w + 1, '', '', '', 7);
      next = _Week(w + 2, '', '', '', 7);
      first = w * 7 + 1;
      round = 1;
      return;
    }
    final done = _i(s['done']);
    final length = math.max(_i(s['length']), 1);
    lesson = readToday ? math.max(done, 1) : done + 1;
    final p = (lesson - 1) % length;
    round = (lesson - 1) ~/ length + 1;
    var wi = 0;
    for (var i = 0; i < weeksRaw.length; i++) {
      final st = _i(weeksRaw[i]['start']);
      if (p >= st && p < st + _i(weeksRaw[i]['size'])) wi = i;
    }
    _Week mk(Map<String, dynamic> w) =>
        _Week(_i(w['week']), '${w['title'] ?? ''}', '${w['title_ml'] ?? ''}', '${w['emoji'] ?? ''}', _i(w['size']));
    week = mk(weeksRaw[wi]);
    next = mk(weeksRaw[(wi + 1) % weeksRaw.length]);
    first = lesson - (p - _i(weeksRaw[wi]['start']));
  }

  late final bool readToday;
  late final int lesson; // today's lesson, 1-based, counted over all time
  late final _Week week;
  late final _Week next;
  late final int first; // lesson number of this week's first step
  late final int round; // 2 = going through the series a second time
}

/// The path: this week's lessons as circles joined by a line, then the start of next week, faded.
class _Path extends StatelessWidget {
  const _Path({required this.j});
  final Map<String, dynamic> j;

  @override
  Widget build(BuildContext context) {
    final at = _Where(j);
    final reading = j['reading'] == null ? null : _m(j['reading']);
    final kind = reading?['kind'] == 'Hadith' ? 'hadith' : 'ayah';
    _State st(int d) => d < at.lesson || (d == at.lesson && at.readToday)
        ? _State.done
        : d == at.lesson
        ? _State.today
        : _State.locked;
    final last = at.first + at.week.size - 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _WeekHeader(week: at.week, from: at.first, round: at.round),
        const SizedBox(height: 6),
        _Trail(
          days: [for (var k = 0; k < at.week.size; k++) at.first + k],
          state: st,
          todayDay: at.lesson,
          lastDay: last,
          kind: kind,
          j: j,
        ),
        const SizedBox(height: 10),
        _WeekHeader(week: at.next, from: last + 1, locked: true),
        const SizedBox(height: 6),
        Opacity(
          opacity: 0.5,
          child: _Trail(
            days: [for (var k = 0; k < math.min(3, at.next.size); k++) last + 1 + k],
            state: (_) => _State.locked,
            todayDay: -1,
            lastDay: -1,
            kind: kind,
            j: j,
            fadeOut: true,
          ),
        ),
      ],
    );
  }
}

class _WeekHeader extends StatelessWidget {
  const _WeekHeader({required this.week, required this.from, this.locked = false, this.round = 1});
  final _Week week;
  final int from;
  final bool locked;
  final int round;

  @override
  Widget build(BuildContext context) {
    final themed = week.title.isNotEmpty;
    final ink = locked ? SioColors.textSecondary : SioColors.text;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                [
                  'WEEK ${week.no}',
                  if (round > 1) 'ROUND $round',
                  'LESSONS $from–${from + week.size - 1}',
                ].join(' · '),
                style: TextStyle(color: locked ? SioColors.textSecondary : SioColors.blue, fontWeight: FontWeight.w800, letterSpacing: 1.2, fontSize: 11.5),
              ),
              const SizedBox(height: 2),
              Text(themed ? week.title : 'Lessons $from–${from + week.size - 1}', style: TextStyle(color: ink, fontWeight: FontWeight.w800, fontSize: 18)),
              if (themed && week.titleMl.isNotEmpty)
                Text(week.titleMl, style: malayalamStyle(color: SioColors.textSecondary, size: 13)),
            ],
          ),
        ),
        if (locked) Icon(Icons.lock_outline_rounded, color: SioColors.textSecondary, size: 20),
      ],
    );
  }
}

enum _State { done, today, locked }

class _Trail extends StatelessWidget {
  const _Trail({
    required this.days,
    required this.state,
    required this.todayDay,
    required this.lastDay,
    required this.kind,
    required this.j,
    this.fadeOut = false,
  });
  final List<int> days;
  final _State Function(int day) state;
  final int todayDay;
  final int lastDay; // the week's last lesson
  final String kind;
  final Map<String, dynamic> j;
  final bool fadeOut;

  static const _gap = 92.0;
  static double _off(int k) => math.sin(k * math.pi / 3) * 64;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final cx = c.maxWidth / 2;
      final pts = [for (var k = 0; k < days.length; k++) Offset(cx + _off(k), 40.0 + k * _gap)];
      final todayIdx = days.indexOf(todayDay);
      final walked = todayIdx >= 0 ? todayIdx : (state(days.first) == _State.done ? days.length - 1 : -1);
      final kids = <Widget>[
        Positioned.fill(
          child: CustomPaint(painter: _LinePainter(points: pts, walked: walked, fadeOut: fadeOut)),
        ),
      ];
      for (var k = 0; k < days.length; k++) {
        final d = days[k];
        final s = state(d);
        final today = s == _State.today;
        final size = today ? 64.0 : 52.0;
        final p = pts[k];
        kids.add(
          Positioned(
            left: p.dx - size / 2,
            top: p.dy - size / 2,
            child: _Node(day: d, state: s, last: d == lastDay, size: size, kind: kind, j: j, todayDay: todayDay),
          ),
        );
        // label beside the circle, on the roomier side
        final right = _off(k) <= 1;
        kids.add(
          Positioned(
            left: right ? p.dx + size / 2 + 12 : null,
            right: right ? null : c.maxWidth - (p.dx - size / 2 - 12),
            top: p.dy - 18,
            child: Column(
              crossAxisAlignment: right ? CrossAxisAlignment.start : CrossAxisAlignment.end,
              children: [
                Text(
                  today ? 'Today' : 'Lesson $d',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: today ? FontWeight.w800 : FontWeight.w600,
                    color: s == _State.locked ? SioColors.textSecondary : (today ? _sio : SioColors.text),
                  ),
                ),
                Text(
                  today ? 'Lesson $d' : (d == lastDay ? 'Week complete' : (s == _State.done ? 'Done' : '')),
                  style: TextStyle(fontSize: 12, color: SioColors.textSecondary),
                ),
              ],
            ),
          ),
        );
      }
      return SizedBox(
        height: 40.0 + (days.length - 1) * _gap + 50,
        child: Stack(clipBehavior: Clip.none, children: kids),
      );
    },
  );
}

/// A thin line joining the circles: SIO blue where done, a light dashed line ahead.
class _LinePainter extends CustomPainter {
  _LinePainter({required this.points, required this.walked, required this.fadeOut});
  final List<Offset> points;
  final int walked;
  final bool fadeOut;

  Path _road(int from, int to) {
    final path = Path()..moveTo(points[from].dx, points[from].dy);
    for (var i = from; i < to; i++) {
      final a = points[i];
      final b = points[i + 1];
      final my = (a.dy + b.dy) / 2;
      path.cubicTo(a.dx, my, b.dx, my, b.dx, b.dy);
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final ahead = _road(0, points.length - 1);
    if (fadeOut) ahead.lineTo(points.last.dx, points.last.dy + 40);
    final dash = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3
      ..color = const Color(0xFFC9D8E8);
    for (final m in ahead.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 12) {
        canvas.drawPath(m.extractPath(d, math.min(d + 6, m.length)), dash);
      }
    }
    if (walked > 0) {
      canvas.drawPath(
        _road(0, walked),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 3.5
          ..color = _sio,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) => old.walked != walked || old.points != points;
}

class _Node extends StatelessWidget {
  const _Node({
    required this.day,
    required this.state,
    required this.last,
    required this.size,
    required this.kind,
    required this.j,
    required this.todayDay,
  });
  final int todayDay;
  final int day;
  final _State state;
  final bool last;
  final double size;
  final String kind;
  final Map<String, dynamic> j;

  Future<void> _tap(BuildContext context) async {
    HapticFeedback.selectionClick();
    if (state == _State.today || (state == _State.done && day == todayDay)) {
      await push(context, AyahReaderScreen(journey: j, games: _games));
      AppState.i.refreshAll();
    } else if (state == _State.done) {
      toast(context, 'Lesson $day is done');
    } else {
      toast(context, 'Lesson $day opens after the ones before it');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = state;
    final today = s == _State.today;
    final Widget inner = switch (s) {
      _State.done => Icon(last ? Icons.flag_rounded : Icons.check_rounded, color: Colors.white, size: size * 0.46),
      _State.today => Icon(kind == 'hadith' ? Icons.format_quote_rounded : Icons.menu_book_rounded, color: _sio, size: size * 0.42),
      _State.locked => last
          ? Icon(Icons.flag_outlined, color: _lockInk, size: size * 0.42)
          : Text('$day', style: const TextStyle(color: _lockInk, fontWeight: FontWeight.w700, fontSize: 15)),
    };
    final circle = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: s == _State.done ? _sio : SioColors.background,
        border: Border.all(
          color: switch (s) {
            _State.done => _sio,
            _State.today => _sio,
            _State.locked => _lockEdge,
          },
          width: today ? 3 : 1.5,
        ),
        boxShadow: today ? [BoxShadow(color: _sio.withValues(alpha: 0.25), blurRadius: 16, spreadRadius: 2)] : null,
      ),
      child: Center(child: inner),
    );
    return Semantics(
      button: true,
      label: 'Lesson $day${today ? ', today' : ''}',
      child: GestureDetector(onTap: () => _tap(context), child: circle),
    );
  }
}

/// After today's reading: a calm confirmation, with a line when a themed week is finished.
Future<void> celebrateSprout(BuildContext context, Map<String, dynamic> r) async {
  final n = _i(r['current']);
  final week = r['week_done'] == null ? null : _m(r['week_done']);
  HapticFeedback.mediumImpact();
  Noor.myStreak = n;
  final title = week != null ? 'Week ${week['week'] ?? ''} complete' : (_games && n > 0 ? 'Day $n done' : 'Done for today');
  final sub = week != null
      ? 'You finished “${week['title']}”. MashaAllah. Next week starts tomorrow.'
      : n <= 1
      ? 'A good start. Come back tomorrow for the next lesson.'
      : 'MashaAllah. $n days in a row. See you tomorrow, in sha Allah.';
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (ctx) => Container(
      decoration: BoxDecoration(color: SioColors.background, borderRadius: const BorderRadius.vertical(top: Radius.circular(26))),
      padding: EdgeInsets.fromLTRB(24, 26, 24, 20 + MediaQuery.of(ctx).padding.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: _sio),
            child: Icon(week != null ? Icons.flag_rounded : Icons.check_rounded, color: Colors.white, size: 34),
          ),
          const SizedBox(height: 14),
          Text(title, textAlign: TextAlign.center, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: SioColors.text)),
          const SizedBox(height: 6),
          Text(sub, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: SioColors.textSecondary, height: 1.4)),
          if (_games && n > 0) ...[
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.local_fire_department_rounded, color: _flame, size: 22),
                const SizedBox(width: 4),
                Text('$n-day streak', style: TextStyle(fontWeight: FontWeight.w800, color: SioColors.text, fontSize: 15)),
              ],
            ),
          ],
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _sio, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Continue', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Kept for older callers; pots are gone.
Future<void> setPot(String pot) async {}
