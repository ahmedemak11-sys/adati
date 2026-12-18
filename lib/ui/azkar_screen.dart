import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../data/settings.dart';
import '../models/entities.dart';
import '../models/prayer.dart';
import '../services/app_events.dart';
import '../services/notifications.dart';
import 'theme.dart';
import 'zikr_session_screen.dart';

/// تبويب الأذكار: الصباح والمساء ووردي الشخصي.
class AzkarScreen extends StatefulWidget {
  const AzkarScreen({super.key, required this.settings});
  final AppSettings settings;

  @override
  State<AzkarScreen> createState() => _AzkarScreenState();
}

class _AzkarScreenState extends State<AzkarScreen> {
  AzkarCategory _category =
      DateTime.now().hour >= 14 ? AzkarCategory.evening : AzkarCategory.morning;
  List<Zikr> _azkar = [];
  Map<int, int> _done = {};

  @override
  void initState() {
    super.initState();
    AppEvents.dataVersion.addListener(_load);
    AppEvents.azkarCategory.addListener(_onRequested);
    _onRequested();
    _load();
  }

  @override
  void dispose() {
    AppEvents.dataVersion.removeListener(_load);
    AppEvents.azkarCategory.removeListener(_onRequested);
    super.dispose();
  }

  void _onRequested() {
    final c = AppEvents.azkarCategory.value;
    if (c == null) return;
    AppEvents.azkarCategory.value = null;
    setState(() => _category = AzkarCategory.values.byName(c));
    _load();
  }

  Future<void> _load() async {
    final list = await AppDatabase.instance.azkar(_category);
    final done = await AppDatabase.instance.azkarDone(dayKey(DateTime.now()));
    if (mounted) {
      setState(() {
        _azkar = list;
        _done = done;
      });
    }
  }

  void _open({int? at}) => Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ZikrSessionScreen(
          category: _category, settings: widget.settings, startAt: at)));

  Color get _accent => switch (_category) {
        AzkarCategory.morning => const Color(0xFFF08C2E),
        AzkarCategory.evening => const Color(0xFF5B7CFA),
        AzkarCategory.personal => const Color(0xFF7C5CFA),
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final completed = _azkar.where((z) => (_done[z.id] ?? 0) >= z.count).length;
    final ratio = _azkar.isEmpty ? 0.0 : completed / _azkar.length;
    return Scaffold(
      appBar: AppBar(title: const Text('الأذكار')),
      floatingActionButton: _category == AzkarCategory.personal
          ? FloatingActionButton.extended(
              onPressed: () => _edit(null),
              icon: const Icon(Icons.add_rounded),
              label: const Text('ذكر جديد'),
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        children: [
          SegmentedButton<AzkarCategory>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                  value: AzkarCategory.morning,
                  icon: Icon(Icons.wb_sunny_rounded),
                  label: Text('الصباح')),
              ButtonSegment(
                  value: AzkarCategory.evening,
                  icon: Icon(Icons.nights_stay_rounded),
                  label: Text('المساء')),
              ButtonSegment(
                  value: AzkarCategory.personal,
                  icon: Icon(Icons.blur_circular_rounded),
                  label: Text('وردي')),
            ],
            selected: {_category},
            onSelectionChanged: (v) {
              setState(() => _category = v.first);
              _load();
            },
          ),
          const SizedBox(height: 16),
          GradientCard(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [_accent, Color.lerp(_accent, Colors.black, 0.45)!],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_category.arabicName,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text(
                        ratio >= 1
                            ? 'خلصتها النهارده، تقبّل الله'
                            : '${arNum(completed)} من ${arNum(_azkar.length)} ذكر',
                        style: const TextStyle(color: Colors.white70),
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                            backgroundColor: Colors.white, foregroundColor: _accent),
                        onPressed: _azkar.isEmpty ? null : () => _open(),
                        icon: Icon(ratio > 0 && ratio < 1
                            ? Icons.play_arrow_rounded
                            : Icons.touch_app_rounded),
                        label: Text(ratio > 0 && ratio < 1 ? 'كمّل' : 'ابدأ'),
                      ),
                    ],
                  ),
                ),
                ProgressRing(
                  value: ratio,
                  size: 86,
                  stroke: 8,
                  color: Colors.white,
                  track: Colors.white24,
                  child: Text('${arNum((ratio * 100).round())}٪',
                      style: const TextStyle(
                          color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
          if (_category == AzkarCategory.personal)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
              child: Text('اضغط مطولًا على أي ذكر عشان تعدّل العدد أو تمسحه.',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ),
          const SizedBox(height: 12),
          for (var i = 0; i < _azkar.length; i++) ...[
            _ZikrTile(
              zikr: _azkar[i],
              done: _done[_azkar[i].id] ?? 0,
              accent: _accent,
              onTap: () => _open(at: i),
              onLongPress:
                  _category == AzkarCategory.personal ? () => _edit(_azkar[i]) : null,
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  Future<void> _edit(Zikr? z) async {
    final text = TextEditingController(text: z?.text ?? '');
    final virtue = TextEditingController(text: z?.virtue ?? '');
    var count = z?.count ?? 100;
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
              20, 0, 20, 24 + MediaQuery.of(ctx).viewInsets.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(z == null ? 'ذكر جديد' : 'تعديل الذكر',
                  style: Theme.of(ctx)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 16),
              TextField(
                controller: text,
                minLines: 2,
                maxLines: 5,
                style: zikrTextStyle.copyWith(fontSize: 18, height: 1.6),
                decoration: const InputDecoration(labelText: 'نص الذكر'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Text('العدد'),
                  const Spacer(),
                  for (final n in [33, 100])
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: ChoiceChip(
                        label: Text(arNum(n)),
                        selected: count == n,
                        onSelected: (_) => setSheet(() => count = n),
                      ),
                    ),
                  IconButton(
                      onPressed: count > 1 ? () => setSheet(() => count--) : null,
                      icon: const Icon(Icons.remove_circle_outline)),
                  Text(arNum(count),
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  IconButton(
                      onPressed: () => setSheet(() => count++),
                      icon: const Icon(Icons.add_circle_outline)),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: virtue,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'الفضل (اختياري)'),
              ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: () => Navigator.pop(ctx, 'save'),
                child: const Text('احفظ'),
              ),
              if (z != null)
                TextButton.icon(
                  onPressed: () => Navigator.pop(ctx, 'delete'),
                  icon: Icon(Icons.delete_outline, color: Theme.of(ctx).colorScheme.error),
                  label: Text('امسح الذكر',
                      style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
                ),
            ],
          ),
        ),
      ),
    );
    if (result == 'save' && text.text.trim().isNotEmpty) {
      if (z == null) {
        await AppDatabase.instance.addZikr(AzkarCategory.personal, text.text.trim(), count,
            virtue: virtue.text.trim());
      } else {
        z
          ..text = text.text.trim()
          ..count = count
          ..virtue = virtue.text.trim();
        await AppDatabase.instance.updateZikr(z);
      }
    } else if (result == 'delete' && z != null) {
      await AppDatabase.instance.deleteZikr(z.id);
    } else {
      return;
    }
    AppEvents.changed();
    NotificationService.rescheduleAll(widget.settings);
  }
}

class _ZikrTile extends StatelessWidget {
  const _ZikrTile({
    required this.zikr,
    required this.done,
    required this.accent,
    required this.onTap,
    this.onLongPress,
  });
  final Zikr zikr;
  final int done;
  final Color accent;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final complete = done >= zikr.count;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  zikr.text.replaceAll('\n', ' '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: zikrTextStyle.copyWith(
                      fontSize: 17, height: 1.7, color: theme.colorScheme.onSurface),
                ),
              ),
              const SizedBox(width: 12),
              ProgressRing(
                value: zikr.count == 0 ? 0 : done / zikr.count,
                size: 48,
                stroke: 4.5,
                color: complete ? AppColors.onTime : accent,
                child: complete
                    ? const Icon(Icons.check_rounded, color: AppColors.onTime)
                    : Text(arNum(zikr.count - done),
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
