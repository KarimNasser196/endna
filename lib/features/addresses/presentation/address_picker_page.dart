import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../domain/entities/customer_address.dart';

class AddressPickerResult {
  const AddressPickerResult({
    required this.label,
    required this.areaName,
    required this.address,
    this.landmark,
    this.latitude,
    this.longitude,
    this.isDefault = false,
  });

  final String label;
  final String areaName;
  final String address;
  final String? landmark;
  final double? latitude;
  final double? longitude;
  final bool isDefault;
}

class AddressPickerPage extends StatefulWidget {
  const AddressPickerPage({super.key, this.initial});

  final CustomerAddress? initial;

  @override
  State<AddressPickerPage> createState() => _AddressPickerPageState();
}

class _AddressPickerPageState extends State<AddressPickerPage> {
  static const _inshas = LatLng(30.386, 31.449);
  final _formKey = GlobalKey<FormState>();
  final _mapController = MapController();
  late final TextEditingController _labelController;
  late final TextEditingController _areaController;
  late final TextEditingController _addressController;
  late final TextEditingController _landmarkController;
  LatLng? _point;
  bool _isDefault = false;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _labelController = TextEditingController(text: initial?.label ?? 'البيت');
    _areaController = TextEditingController(
      text: initial?.areaName ?? 'إنشاص الرمل',
    );
    _addressController = TextEditingController(text: initial?.address ?? '');
    _landmarkController = TextEditingController(text: initial?.landmark ?? '');
    _isDefault = initial?.isDefault ?? false;
    if (initial?.latitude != null && initial?.longitude != null) {
      _point = LatLng(initial!.latitude!, initial.longitude!);
    }
  }

  @override
  void dispose() {
    _labelController.dispose();
    _areaController.dispose();
    _addressController.dispose();
    _landmarkController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final point = _point ?? _inshas;
    return Scaffold(
      appBar: AppBar(title: const Text('حدد عنوان التوصيل')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: SizedBox(
                height: 300,
                child: FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: point,
                    initialZoom: 15,
                    onTap: (_, tappedPoint) =>
                        setState(() => _point = tappedPoint),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.endna.customer',
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: point,
                          width: 48,
                          height: 48,
                          child: const Icon(
                            Icons.location_pin,
                            color: AppColors.orange,
                            size: 44,
                          ),
                        ),
                      ],
                    ),
                    const Align(
                      alignment: Alignment.bottomLeft,
                      child: ColoredBox(
                        color: Colors.white70,
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3,
                          ),
                          child: Text(
                            '© OpenStreetMap contributors',
                            style: TextStyle(fontSize: 10),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _locating ? null : _useCurrentLocation,
              icon: _locating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location),
              label: Text(
                _locating ? 'بنجيب موقعك…' : 'استخدم موقعي الحالي GPS',
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'حرّك الخريطة واضغط على مكان البيت بالضبط. تقدر تكمل العنوان يدويًا لو مش عايز تستخدم GPS.',
              style: TextStyle(color: AppColors.muted, height: 1.6),
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _labelController,
              decoration: const InputDecoration(
                labelText: 'اسم العنوان',
                hintText: 'البيت، الشغل، عند أهلي…',
              ),
              validator: _required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _areaController,
              decoration: const InputDecoration(labelText: 'المنطقة'),
              validator: _required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _addressController,
              decoration: const InputDecoration(
                labelText: 'العنوان بالتفصيل',
                hintText: 'الشارع واسم البيت أو العمارة والدور',
              ),
              validator: _required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _landmarkController,
              decoration: const InputDecoration(
                labelText: 'علامة مميزة (اختياري)',
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _isDefault,
              onChanged: (value) => setState(() => _isDefault = value),
              title: const Text('ده عنواني الأساسي'),
            ),
            const SizedBox(height: 12),
            FilledButton(onPressed: _save, child: const Text('حفظ العنوان')),
          ],
        ),
      ),
    );
  }

  Future<void> _useCurrentLocation() async {
    setState(() => _locating = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _showMessage('شغّل GPS من إعدادات الهاتف وحاول تاني.');
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _showMessage(
          'إذن الموقع مقفول. تقدر تحدد النقطة على الخريطة أو تكتب العنوان يدويًا.',
        );
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      final point = LatLng(position.latitude, position.longitude);
      if (!mounted) return;
      setState(() => _point = point);
      _mapController.move(point, 17);
      _showMessage('حددنا موقعك. اتأكد إن الدبوس على مكان التوصيل.');
    } catch (_) {
      _showMessage('معرفناش نجيب موقعك دلوقتي. حدد النقطة على الخريطة.');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      AddressPickerResult(
        label: _labelController.text.trim(),
        areaName: _areaController.text.trim(),
        address: _addressController.text.trim(),
        landmark: _landmarkController.text.trim().isEmpty
            ? null
            : _landmarkController.text.trim(),
        latitude: _point?.latitude,
        longitude: _point?.longitude,
        isDefault: _isDefault,
      ),
    );
  }

  String? _required(String? value) {
    if (value == null || value.trim().length < 2) return 'الحقل ده مطلوب';
    return null;
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}
