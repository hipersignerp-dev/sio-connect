
import 'package:material_ui/material_ui.dart';

/// (Formerly a sprout character; now a plain status badge and reminder lines.) Noor: SIO Connect's little sprout in an SIO-blue pot. One ayah a day waters it. It grows with the streak
/// (seedling → sprout → growing → first bud → in bloom), gets thirsty through the day while today's ayah waits,
/// and dries up when a day is missed. The same pictures are used by the home-screen widgets and notifications.
enum NoorMood {
  happy, // read today
  hello, // morning, not read yet
  waiting, // afternoon
  worried, // evening: thirsty
  urgent, // late night: very thirsty
  out, // a day was missed: dried up
  celebrate, // just read
}

/// Which mood fits right now.
NoorMood noorMood({required bool readToday, required int streak, required bool missedYesterday, DateTime? now}) {
  final h = (now ?? DateTime.now()).hour;
  if (readToday) return NoorMood.happy;
  if (missedYesterday && streak == 0) return NoorMood.out;
  if (h < 12) return NoorMood.hello;
  if (h < 17) return NoorMood.waiting;
  if (h < 21) return NoorMood.worried;
  return NoorMood.urgent;
}

/// How big the sprout has grown: 0 seedling (days 0–2), 1 sprout (3–6), 2 growing (7–29), 3 first bud (30–99),
/// 4 in bloom (100+).
int sproutStage(int streak) => streak >= 100
    ? 4
    : streak >= 30
    ? 3
    : streak >= 7
    ? 2
    : streak >= 3
    ? 1
    : 0;

const sproutStageNames = ['Tiny seedling', 'Little sprout', 'Growing', 'First bud', 'In bloom'];

/// Pot colours, won from the chests: one new colour for each week of the series completed.
const potColours = <String, (String, Color)>{
  'blue': ('SIO Blue', Color(0xFF1A62A8)),
  'green': ('Leaf Green', Color(0xFF3E9B4F)),
  'red': ('SIO Red', Color(0xFFC8202A)),
  'purple': ('Royal Purple', Color(0xFF6A4BC4)),
  'orange': ('Sunset Orange', Color(0xFFE87A2A)),
  'teal': ('Ocean Teal', Color(0xFF1C9A9A)),
  'pink': ('Rose Pink', Color(0xFFE2607F)),
  'gold': ('Golden', Color(0xFFE0A800)),
};
const _stageAt = [0, 3, 7, 30, 100];

/// "4 more days until your first bud" (null when fully grown).
String? nextGrowth(int streak) {
  final st = sproutStage(streak);
  if (st >= 4) return null;
  final left = _stageAt[st + 1] - streak;
  final what = ['it sprouts', 'it starts growing', 'its first bud', 'it blooms'][st];
  return left == 1 ? '1 more day until $what' : '$left more days until $what';
}


/// The reminder line for the moment: plain and respectful, a different one each day (picked by the date).
String noorLine(NoorMood m, {int streak = 0, String name = '', bool games = true, DateTime? now}) {
  final n = name.isEmpty ? '' : ', $name';
  final s = games && streak > 0;
  final lines = switch (m) {
    NoorMood.happy || NoorMood.celebrate => [
      if (s) '$streak-day streak. Done for today.',
      'Today’s reading is done. See you tomorrow, in sha Allah.',
      'Done for today. MashaAllah$n.',
    ],
    NoorMood.hello => [
      'Assalamu alaikum$n. Today’s ayah is ready.',
      'Start the day with today’s ayah.',
      if (s) 'Day ${streak + 1} is waiting. Two minutes.',
    ],
    NoorMood.waiting => [
      'Today’s ayah is waiting$n.',
      'A short break for today’s ayah?',
      if (s) 'Keep your $streak-day streak going.',
    ],
    NoorMood.worried => [
      if (s) 'Your $streak-day streak ends tonight if you skip today.',
      'Today’s ayah is still waiting$n.',
      'Two minutes before the day ends?',
    ],
    NoorMood.urgent => [
      if (s) 'Last hours to keep your $streak-day streak.',
      'One ayah before you sleep$n?',
      'The day is almost over. Today’s ayah is still waiting.',
    ],
    NoorMood.out => [
      'A new start today$n. Read today’s ayah.',
      'Missed a day? Start again today.',
      'Every day is a new start. Today’s ayah is ready.',
    ],
  };
  final d = now ?? DateTime.now();
  return lines[(d.year * 400 + d.month * 31 + d.day) % lines.length];
}

/// The sprout, gently swaying on screen.
class Noor extends StatefulWidget {
  const Noor({super.key, required this.mood, this.size = 96, this.animate = true, this.stage, this.pot});
  final NoorMood mood;
  final double size;
  final bool animate;

  /// Growth stage 0–4; null = the signed-in person's sprout ([Noor.myStreak]).
  final int? stage;

  /// Pot colour key ([potColours]); null = the signed-in person's pot ([Noor.myPot]).
  final String? pot;

  /// The signed-in person's streak, so every Noor on screen shows their sprout at the right size.
  static int myStreak = 0;

  /// The signed-in person's chosen pot.
  static String myPot = 'blue';

  @override
  State<Noor> createState() => _NoorState();
}

class _NoorState extends State<Noor> {
  @override
  Widget build(BuildContext context) {
    // A simple round badge in SIO blue: no character, just what the moment is about.
    final (IconData icon, Color bg, Color fg) = switch (widget.mood) {
      NoorMood.happy || NoorMood.celebrate => (Icons.check_rounded, const Color(0xFF1A62A8), Colors.white),
      NoorMood.hello || NoorMood.waiting => (Icons.menu_book_rounded, const Color(0xFFE6F0FA), const Color(0xFF1A62A8)),
      NoorMood.worried || NoorMood.urgent => (Icons.schedule_rounded, const Color(0xFFFFF1E3), const Color(0xFFD9650B)),
      NoorMood.out => (Icons.refresh_rounded, const Color(0xFFEDF1F5), const Color(0xFF6B7785)),
    };
    final d = widget.size * 0.72;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Center(
        child: Container(
          width: d,
          height: d,
          decoration: BoxDecoration(shape: BoxShape.circle, color: bg),
          child: Icon(icon, color: fg, size: d * 0.5),
        ),
      ),
    );
  }
}

class NoorSays extends StatelessWidget {
  const NoorSays({super.key, required this.mood, required this.text, this.light = false, this.size = 64});
  final NoorMood mood;
  final String text;
  final bool light; // on a dark/blue background
  final double size;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Noor(mood: mood, size: size),
      const SizedBox(width: 8),
      Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: light ? Colors.white.withValues(alpha: 0.16) : Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(4),
              topRight: Radius.circular(16),
              bottomLeft: Radius.circular(16),
              bottomRight: Radius.circular(16),
            ),
          ),
          child: Text(
            text,
            style: TextStyle(
              color: light ? Colors.white : Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.w700,
              height: 1.3,
            ),
          ),
        ),
      ),
    ],
  );
}
