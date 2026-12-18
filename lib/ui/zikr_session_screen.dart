import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../data/settings.dart';
import '../models/entities.dart';
import '../models/prayer.dart';
import '../services/app_events.dart';
import '../services/notifications.dart';
import 'theme.dart';

/// جلسة أذكار: ذكر في كل صفحة، بعداد كبير، وبينقل للي بعده لوحده.
class ZikrSessionScreen extends StatefulWidget {
  const ZikrSessionScreen(
      {super.key, required this.category, required this.settings, this.startAt});
  final AzkarCategory category;
  final AppSettings settings;
  final int? startAt;

  @override
  State<ZikrSessionScreen> createState() => _ZikrSessionScreenState();
}

class _ZikrSessionScreenState extends State<ZikrSessionScreen> {
  final _page = PageController();
  List<Zikr> _azkar = [];
  Map<int, int> _done = {};
  int _index = 0;
  bool _loaded = false;
  late double _fontSize;
  final String _day = dayKey(DateTime.now());

  @override
  void initState() {
    super.initState();
    _fontSize = widget.settings.prefs.getDouble('zikrFontSize') ?? 22;
    _load();
  }

  Future<void> _load() async {
    final list = await AppDatabase.instance.azkar(widget.category);
    final done = await AppDatabase.instance.azkarDone(_day);
    var start = widget.startAt ??
        list.indexWhere((z) => (done[z.id] ?? 0) < z.count);
    if (start < 0) start = 0;
    setState(() {
      _azkar = list;
      _done = done;
      _index = start;
      _loaded = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_page.hasClients && start > 0) _page.jumpToPage(start);
    });
  }

  int get _completed => _azkar.where((z) => (_done[z.id] ?? 0) >= z.count).length;
  bool get _allDone => _azkar.isNotEmpty && _completed == _azkar.length;

  Future<void> _count(Zikr z, {int by = 1}) async {
    final current = _done[z.id] ?? 0;
    if (current >= z.count && by > 0) {
      _next();
      return;
    }
    final v = (current + by).clamp(0, z.count);
    setState(() => _done[z.id] = v);
    await AppDatabase.instance.setZikrDone(_day, z.id, v);
    if (v >= z.count && by > 0) {
      HapticFeedback.heavyImpact();
      AppEvents.changed();
      if (_allDone) {
        NotificationService.rescheduleAll(widget.settings);
      } else {
        Future.delayed(const Duration(milliseconds: 350), _next);
      }
    } else {
      HapticFeedback.selectionClick();
    }
  }

  void _next() {
    final i = _azkar.indexWhere((z) => (_done[z.id] ?? 0) < z.count, _index + 1);
    final target = i >= 0
        ? i
        : _azkar.indexWhere((z) => (_done[z.id] ?? 0) < z.count);
    if (target >= 0 && _page.hasClients) {
      _page.animateToPage(target,
          duration: const Duration(milliseconds: 400), curve: Curves.easeOutCubic);
    }
  }

  void _setFont(double v) {
    setState(() => _fontSize = v.clamp(16, 36));
    widget.settings.prefs.setDouble('zikrFontSize', _fontSize);
  }

  @override
  void dispose() {
    AppEvents.changed();
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = switch (widget.category) {
      AzkarCategory.morning => const Color(0xFFF08C2E),
      AzkarCategory.evening => const Color(0xFF5B7CFA),
      AzkarCategory.personal => const Color(0xFF7C5CFA),
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.category.arabicName),
        actions: [
          IconButton(
              onPressed: () => _setFont(_fontSize - 2),
              icon: const Icon(Icons.text_decrease_rounded)),
          IconButton(
              onPressed: () => _setFont(_fontSize + 2),
              icon: const Icon(Icons.text_increase_rounded)),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(28),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: _azkar.isEmpty ? 0 : _completed / _azkar.length,
                      minHeight: 8,
                      color: accent,
                      backgroundColor: accent.withValues(alpha: 0.15),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text('${arNum(_completed)}/${arNum(_azkar.length)}',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : _azkar.isEmpty
              ? const Center(child: Text('مفيش أذكار هنا لسه'))
              : Column(
                  children: [
                    if (_allDone)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                        child: GradientCard(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              const Icon(Icons.celebration_rounded, color: AppColors.gold),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Text('خلصت كله، تقبّل الله منك 🤍',
                                    style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 16)),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: const Text('تمام',
                                    style: TextStyle(color: Colors.white)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    Expanded(
                      child: PageView.builder(
                        controller: _page,
                        itemCount: _azkar.length,
                        onPageChanged: (i) => setState(() => _index = i),
                        itemBuilder: (context, i) => _ZikrPage(
                          zikr: _azkar[i],
                          done: _done[_azkar[i].id] ?? 0,
                          fontSize: _fontSize,
                          accent: accent,
                          position: i + 1,
                          total: _azkar.length,
                          onTap: () => _count(_azkar[i]),
                        ),
                      ),
                    ),
                    _counterBar(theme, accent),
                  ],
                ),
    );
  }

  Widget _counterBar(ThemeData theme, Color accent) {
    final z = _azkar[_index];
    final done = _done[z.id] ?? 0;
    final complete = done >= z.count;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: Row(
          children: [
            IconButton.filledTonal(
              onPressed: done > 0 ? () => _count(z, by: -1) : null,
              icon: const Icon(Icons.remove_rounded),
              tooltip: 'رجّع عدّة',
            ),
            const Spacer(),
            GestureDetector(
              onTap: () => _count(z),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: complete
                      ? const LinearGradient(colors: [AppColors.onTime, Color(0xFF0E7A4E)])
                      : LinearGradient(colors: [accent, Color.lerp(accent, Colors.black, 0.3)!]),
                  boxShadow: [
                    BoxShadow(
                        color: (complete ? AppColors.onTime : accent).withValues(alpha: 0.4),
                        blurRadius: 18,
                        offset: const Offset(0, 6)),
                  ],
                ),
                child: Center(
                  child: complete
                      ? const Icon(Icons.check_rounded, color: Colors.white, size: 44)
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(arNum(z.count - done),
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 32,
                                    fontWeight: FontWeight.w800,
                                    height: 1)),
                            const Text('باقي',
                                style: TextStyle(color: Colors.white70, fontSize: 11)),
                          ],
                        ),
                ),
              ),
            ),
            const Spacer(),
            IconButton.filledTonal(
              onPressed: _index < _azkar.length - 1
                  ? () => _page.nextPage(
                      duration: const Duration(milliseconds: 300), curve: Curves.easeOut)
                  : null,
              icon: const Icon(Icons.arrow_forward_rounded),
              tooltip: 'اللي بعده',
            ),
          ],
        ),
      ),
    );
  }
}

class _ZikrPage extends StatelessWidget {
  const _ZikrPage({
    required this.zikr,
    required this.done,
    required this.fontSize,
    required this.accent,
    required this.position,
    required this.total,
    required this.onTap,
  });
  final Zikr zikr;
  final int done;
  final double fontSize;
  final Color accent;
  final int position, total;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final complete = done >= zikr.count;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text('${arNum(position)} من ${arNum(total)}',
                    style: TextStyle(color: accent, fontWeight: FontWeight.w700)),
              ),
              const Spacer(),
              Text(
                zikr.count == 1 ? 'مرة واحدة' : '${arNum(done)} من ${arNum(zikr.count)} مرة',
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: complete ? AppColors.onTime : theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                  color: complete
                      ? AppColors.onTime.withValues(alpha: 0.6)
                      : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                  width: complete ? 2 : 1),
            ),
            child: Text(
              zikr.text,
              textAlign: TextAlign.center,
              style: zikrTextStyle.copyWith(
                  fontSize: fontSize, color: theme.colorScheme.onSurface),
            ),
          ),
          if (zikr.virtue.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.gold.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.auto_awesome_rounded, color: AppColors.gold, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('فضله',
                            style: TextStyle(
                                fontWeight: FontWeight.w800, color: Color(0xFF9A7413))),
                        const SizedBox(height: 4),
                        Text(zikr.virtue, style: const TextStyle(height: 1.6)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (zikr.source.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('المصدر: ${zikr.source}',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
          const SizedBox(height: 8),
          Text('اضغط على الذكر أو على الدايرة عشان تعدّ',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7))),
        ],
      ),
    );
  }
}
