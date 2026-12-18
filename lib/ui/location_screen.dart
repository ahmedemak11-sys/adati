import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

import '../data/cities.dart';
import '../data/settings.dart';
import '../services/notifications.dart';
import 'today_screen.dart';

/// اختيار الموقع: بالـ GPS (شغال من غير نت) أو من لستة المدن.
class LocationScreen extends StatefulWidget {
  const LocationScreen({super.key, required this.settings, this.firstRun = false});
  final AppSettings settings;
  final bool firstRun;

  @override
  State<LocationScreen> createState() => _LocationScreenState();
}

class _LocationScreenState extends State<LocationScreen> {
  bool _locating = false;
  String? _error;

  Future<void> _save(double lat, double lng, String name) async {
    await widget.settings.setLocation(lat, lng, name);
    if (widget.firstRun) await NotificationService.requestPermissions();
    await NotificationService.rescheduleAll(widget.settings);
    if (!mounted) return;
    if (widget.firstRun) {
      Navigator.of(context).pushReplacement(MaterialPageRoute(
          builder: (_) => TodayScreen(settings: widget.settings)));
    } else {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _useGps() async {
    setState(() {
      _locating = true;
      _error = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw 'شغّل الـ GPS (الموقع) من إعدادات الموبايل الأول';
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        throw 'محتاج إذن الموقع، أو اختار مدينتك من اللستة';
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 45),
        ),
      );
      await _save(pos.latitude, pos.longitude, 'موقعي الحالي');
    } catch (e) {
      setState(() => _error = e is String
          ? e
          : 'معرفتش أحدد الموقع، جرّب تاني في مكان مفتوح أو اختار مدينتك');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(widget.firstRun ? 'أهلًا بيك في عادتي' : 'الموقع')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.firstRun)
            const Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: Text(
                'عشان أحسب مواقيت الصلاة بدقة، محتاج أعرف إنت فين. '
                'الحساب بيتم على موبايلك من غير إنترنت.',
                style: TextStyle(fontSize: 16),
              ),
            ),
          FilledButton.icon(
            onPressed: _locating ? null : _useGps,
            icon: _locating
                ? const SizedBox(
                    width: 18, height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.my_location),
            label: Text(_locating ? 'بحدد موقعك...' : 'استخدم موقعي الحالي (GPS)'),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!, style: TextStyle(color: scheme.error)),
            ),
          const SizedBox(height: 24),
          Text('أو اختار مدينتك', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final c in egyptCities)
            ListTile(
              title: Text(c.name),
              trailing: c.name == widget.settings.locationName &&
                      widget.settings.hasLocation
                  ? Icon(Icons.check, color: scheme.primary)
                  : null,
              onTap: () => _save(c.lat, c.lng, c.name),
            ),
        ],
      ),
    );
  }
}
