import 'package:material_ui/material_ui.dart';
import 'package:ota_update/ota_update.dart';

import '../services/updates.dart';

/// كارت "فيه تحديث" في أعلى الشاشة الرئيسية.
class UpdateBanner extends StatelessWidget {
  const UpdateBanner({super.key, required this.update});
  final AppUpdate update;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.secondaryContainer,
      child: ListTile(
        leading: const Icon(Icons.system_update),
        title: Text('فيه نسخة جديدة (${update.versionName})'),
        subtitle: const Text('بياناتك هتفضل زي ما هي'),
        trailing: FilledButton(
          onPressed: () => showUpdateDialog(context, update),
          child: const Text('حدّث'),
        ),
      ),
    );
  }
}

Future<void> showUpdateDialog(BuildContext context, AppUpdate update) =>
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _UpdateDialog(update: update),
    );

class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog({required this.update});
  final AppUpdate update;

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  bool _started = false;
  double? _progress;
  String? _message;

  void _start() {
    setState(() {
      _started = true;
      _message = 'بنزّل التحديث...';
    });
    UpdateService.install(widget.update).listen(
      (e) {
        if (!mounted) return;
        setState(() {
          switch (e.status) {
            case OtaStatus.DOWNLOADING:
              _progress = (double.tryParse(e.value ?? '') ?? 0) / 100;
            case OtaStatus.INSTALLING:
            case OtaStatus.INSTALLATION_DONE:
              _progress = 1;
              _message = 'دوس "تحديث" في الشاشة اللي هتظهر';
            case OtaStatus.PERMISSION_NOT_GRANTED_ERROR:
              _message = 'اسمح لعادتي بتثبيت التطبيقات من الإعدادات وجرّب تاني';
              _started = false;
            default:
              _message = 'حصلت مشكلة في التنزيل، اتأكد من النت وجرّب تاني';
              _started = false;
          }
        });
      },
      onError: (_) {
        if (mounted) {
          setState(() {
            _message = 'حصلت مشكلة في التنزيل، اتأكد من النت وجرّب تاني';
            _started = false;
          });
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.update;
    return AlertDialog(
      title: Text('تحديث ${u.versionName}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (u.notes.isNotEmpty) Text(u.notes),
            if (_started || _message != null) const SizedBox(height: 16),
            if (_started) LinearProgressIndicator(value: _progress),
            if (_message != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_message!),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('بعدين'),
        ),
        FilledButton(
          onPressed: _started ? null : _start,
          child: const Text('نزّل وثبّت'),
        ),
      ],
    );
  }
}
