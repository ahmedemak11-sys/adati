import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// ألوان وخطوط عادتي: أخضر زمردي هادي مع لمسة دهبي.
class AppColors {
  static const emerald = Color(0xFF0B7A5C);
  static const deep = Color(0xFF064E3B);
  static const teal = Color(0xFF0F9D7A);
  static const gold = Color(0xFFD4A72C);
  static const sand = Color(0xFFF6F2E9);
  static const night = Color(0xFF0B1412);
  static const nightCard = Color(0xFF15241F);

  static const onTime = Color(0xFF16A36A);
  static const late = Color(0xFFE6A100);
  static const qada = Color(0xFF5B7CFA);
  static const missed = Color(0xFFE5484D);

  static const headerGradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [Color(0xFF0E8C69), Color(0xFF064E3B)],
  );

  static const nightGradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [Color(0xFF1E3A5F), Color(0xFF0B1A2E)],
  );

  static const goldGradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [Color(0xFFE9C25A), Color(0xFFB8861B)],
  );
}

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.emerald,
    brightness: b,
  ).copyWith(
    primary: dark ? const Color(0xFF4FD1A5) : AppColors.emerald,
    secondary: AppColors.gold,
    surface: dark ? AppColors.night : AppColors.sand,
    surfaceContainerLow: dark ? AppColors.nightCard : Colors.white,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Tajawal',
    scaffoldBackgroundColor: scheme.surface,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: 'Tajawal'),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'Tajawal',
        fontSize: 24,
        fontWeight: FontWeight.w800,
        color: scheme.onSurface,
      ),
    ),
    cardTheme: CardThemeData(
      color: scheme.surfaceContainerLow,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(
            color: dark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: dark ? AppColors.nightCard : Colors.white,
      indicatorColor: scheme.primary.withValues(alpha: 0.15),
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontFamily: 'Tajawal',
            fontSize: 12,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          )),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(
            fontFamily: 'Tajawal', fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: dark ? AppColors.nightCard : Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF3F0E8),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

/// خط الأذكار والآيات.
const zikrTextStyle = TextStyle(
  fontFamily: 'Amiri',
  fontSize: 22,
  height: 2.0,
);

/// حلقة تقدم دائرية بنص في النص.
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    this.size = 64,
    this.stroke = 7,
    this.color,
    this.track,
    this.child,
  });
  final double value;
  final double size;
  final double stroke;
  final Color? color;
  final Color? track;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.clamp(0, 1)),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => CustomPaint(
          painter: _RingPainter(v, c, track ?? c.withValues(alpha: 0.15), stroke),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value, this.color, this.track, this.stroke);
  final double value;
  final Color color, track;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final r = rect.deflate(stroke / 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(r, 0, math.pi * 2, false, p..color = track);
    if (value > 0) {
      canvas.drawArc(r, -math.pi / 2, math.pi * 2 * value, false, p..color = color);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.color != color || old.track != track;
}

/// خلفية زخرفية خفيفة (نجمة إسلامية ثمانية) للكروت الملونة.
class PatternPainter extends CustomPainter {
  PatternPainter({this.color = const Color(0x14FFFFFF)});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    const step = 56.0;
    for (var y = -step / 2; y < size.height + step; y += step) {
      for (var x = -step / 2; x < size.width + step; x += step) {
        _star(canvas, Offset(x, y), 16, p);
      }
    }
  }

  void _star(Canvas c, Offset o, double r, Paint p) {
    for (final rot in [0.0, math.pi / 4]) {
      final path = Path();
      for (var i = 0; i < 4; i++) {
        final a = rot + i * math.pi / 2;
        final pt = o + Offset(math.cos(a) * r, math.sin(a) * r);
        if (i == 0) {
          path.moveTo(pt.dx, pt.dy);
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
      }
      path.close();
      c.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// كارت متدرج بخلفية زخرفية.
class GradientCard extends StatelessWidget {
  const GradientCard({
    super.key,
    required this.child,
    this.gradient = AppColors.headerGradient,
    this.padding = const EdgeInsets.all(20),
    this.radius = 26,
  });
  final Widget child;
  final Gradient gradient;
  final EdgeInsets padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: CustomPaint(
          painter: PatternPainter(),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(title,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800)),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// أيقونة دايرية ملونة.
class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key, required this.color, this.size = 44});
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(size / 3),
        ),
        child: Icon(icon, color: color, size: size * 0.52),
      );
}

/// أيقونات العادات المتاحة.
const habitIcons = <String, (IconData, Color)>{
  'charity': (Icons.volunteer_activism, Color(0xFFE5484D)),
  'fasting': (Icons.nightlight_round, Color(0xFF5B7CFA)),
  'qiyam': (Icons.bedtime, Color(0xFF7C5CFA)),
  'parents': (Icons.family_restroom, Color(0xFFF08C2E)),
  'mosque': (Icons.mosque, Color(0xFF0B7A5C)),
  'book': (Icons.menu_book, Color(0xFF0F9D7A)),
  'water': (Icons.water_drop, Color(0xFF1C9BE5)),
  'sport': (Icons.fitness_center, Color(0xFFD4A72C)),
  'heart': (Icons.favorite, Color(0xFFE5487D)),
  'star': (Icons.star_rounded, Color(0xFFD4A72C)),
};

(IconData, Color) habitIconFor(String key) =>
    habitIcons[key] ?? habitIcons['star']!;

/// أرقام عربية (٠١٢...) للعرض.
String arNum(Object n) {
  const digits = '٠١٢٣٤٥٦٧٨٩';
  return n.toString().replaceAllMapped(
      RegExp(r'[0-9]'), (m) => digits[int.parse(m[0]!)]);
}
