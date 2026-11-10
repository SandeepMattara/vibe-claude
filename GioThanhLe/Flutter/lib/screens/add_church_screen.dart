import 'dart:io';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

import '../custom_churches.dart';
import '../models.dart';
import 'parish_detail_screen.dart';

/// Thêm (hoặc sửa) một nhà thờ chưa có trong danh sách: ảnh, tên, địa chỉ,
/// vị trí GPS, giờ lễ từng ngày. Lưu trên máy.
class AddChurchScreen extends StatefulWidget {
  const AddChurchScreen({super.key, this.editing});

  final Parish? editing;

  @override
  State<AddChurchScreen> createState() => _AddChurchScreenState();
}

class _AddChurchScreenState extends State<AddChurchScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.editing?.title);
  late final _address = TextEditingController(text: widget.editing?.address);
  late String? _image = widget.editing?.image;
  late double? _lat = widget.editing?.lat, _lng = widget.editing?.lng;
  late final List<List<String>> _times = [
    for (var d = 0; d < 7; d++) [...?widget.editing?.massTimes[d]],
  ];
  bool _locating = false, _saving = false;

  @override
  void initState() {
    super.initState();
    // Thêm mới: lấy luôn vị trí hiện tại (thường đang đứng ở nhà thờ).
    if (widget.editing == null) _useLocation();
  }

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource src) async {
    try {
      final x = await ImagePicker().pickImage(
        source: src,
        maxWidth: 1600,
        imageQuality: 82,
      );
      if (x == null) return;
      final kept = await CustomChurches.instance.keepImage(x.path);
      setState(() => _image = kept);
    } catch (e) {
      _snack(
        'Không mở được ${src == ImageSource.camera ? 'máy ảnh' : 'thư viện ảnh'}',
      );
    }
  }

  Future<void> _useLocation() async {
    setState(() => _locating = true);
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        _snack('Cần quyền vị trí để lưu toạ độ nhà thờ');
        return;
      }
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      setState(() {
        _lat = p.latitude;
        _lng = p.longitude;
      });
    } catch (_) {
      _snack('Không lấy được vị trí, thử lại sau');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _addTime(int day) async {
    final t = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 17, minute: 30),
      helpText: 'Giờ lễ ${dayLabels[day]}',
      builder: (c, child) => MediaQuery(
        data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (t == null) return;
    final s =
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    setState(() {
      if (!_times[day].contains(s)) _times[day] = [..._times[day], s]..sort();
    });
  }

  /// Chép giờ lễ Thứ Hai sang Thứ Ba → Thứ Bảy (ngày thường thường giống nhau).
  void _copyWeekdays() {
    setState(() {
      for (var d = 2; d <= 6; d++) {
        _times[d] = [..._times[1]];
      }
    });
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final p = await CustomChurches.instance.save(
      id: widget.editing?.url.substring('custom:'.length),
      name: _name.text.trim(),
      address: _address.text.trim(),
      lat: _lat,
      lng: _lng,
      image: _image,
      massTimes: _times,
    );
    if (!mounted) return;
    final all = await CustomChurches.instance.load();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ParishDetailScreen(parish: p, all: all),
      ),
    );
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.editing == null ? 'Thêm nhà thờ' : 'Sửa nhà thờ'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: const Text('Lưu'),
          ),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Ảnh
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: _image == null
                    ? Container(
                        color: scheme.surfaceContainerHighest,
                        child: Icon(
                          Icons.add_a_photo_outlined,
                          size: 48,
                          color: scheme.outline,
                        ),
                      )
                    : Image.file(File(_image!), fit: BoxFit.cover),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickImage(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Chụp ảnh'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickImage(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Chọn ảnh'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Tên nhà thờ *',
                hintText: 'VD: Nhà thờ Giáo xứ Thánh Giuse',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'Nhập tên nhà thờ' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _address,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Địa chỉ',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.place_outlined),
              title: Text(
                _lat == null
                    ? 'Chưa có vị trí'
                    : 'Vị trí: ${_lat!.toStringAsFixed(5)}, ${_lng!.toStringAsFixed(5)}',
              ),
              subtitle: const Text(
                'Dùng để tính khoảng cách và hiện trên bản đồ',
              ),
              trailing: _locating
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : TextButton(
                      onPressed: _useLocation,
                      child: const Text('Lấy vị trí'),
                    ),
            ),
            const Divider(height: 24),
            Row(
              children: [
                Expanded(
                  child: Text('Giờ lễ', style: theme.textTheme.titleMedium),
                ),
                if (_times[1].isNotEmpty)
                  TextButton(
                    onPressed: _copyWeekdays,
                    child: const Text('Chép T2 cho T3–T7'),
                  ),
              ],
            ),
            for (var d = 0; d < 7; d++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 92,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(dayLabels[d]),
                      ),
                    ),
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          for (final t in _times[d])
                            InputChip(
                              label: Text(t),
                              onDeleted: () => setState(
                                () => _times[d] = [..._times[d]]..remove(t),
                              ),
                            ),
                          ActionChip(
                            avatar: const Icon(Icons.add, size: 18),
                            label: const Text('Thêm'),
                            onPressed: () => _addTime(d),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.check),
              label: const Text('Lưu nhà thờ'),
            ),
            const SizedBox(height: 8),
            Text(
              'Nhà thờ bạn thêm chỉ lưu trên máy này, dùng được với Yêu thích, '
              'Nhắc giờ lễ và Bản đồ.',
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
