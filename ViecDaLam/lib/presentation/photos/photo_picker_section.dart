import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/device.dart';
import 'photo_widgets.dart';

/// Ảnh đang chọn trong form: ảnh đã lưu (tương đối) hoặc ảnh mới (đường dẫn tạm).
class PhotoSelection {
  const PhotoSelection.none() : stored = null, pickedPath = null;
  const PhotoSelection.stored(String this.stored) : pickedPath = null;
  const PhotoSelection.picked(String this.pickedPath) : stored = null;

  final String? stored;
  final String? pickedPath;

  bool get isEmpty => stored == null && pickedPath == null;
}

class PhotoPickerSection extends StatefulWidget {
  const PhotoPickerSection({
    super.key,
    required this.value,
    required this.onChanged,
    this.onSkip,
  });

  final PhotoSelection value;
  final ValueChanged<PhotoSelection> onChanged;

  /// Nút "Bỏ qua": ghi luôn không kèm ảnh. Null thì không hiện.
  final VoidCallback? onSkip;

  @override
  State<PhotoPickerSection> createState() => _PhotoPickerSectionState();
}

class _PhotoPickerSectionState extends State<PhotoPickerSection> {
  final _picker = ImagePicker();
  bool _hasCamera = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    Device.hasCamera().then((v) {
      if (mounted) setState(() => _hasCamera = v);
    });
  }

  Future<void> _pick(ImageSource source) async {
    setState(() => _busy = true);
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 2048,
        maxHeight: 2048,
        imageQuality: 85,
      );
      if (file != null) widget.onChanged(PhotoSelection.picked(file.path));
    } on PlatformException catch (e) {
      if (mounted) await _showPickError(e, source);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showPickError(PlatformException e, ImageSource source) async {
    final denied = e.code.contains('denied');
    final what = source == ImageSource.camera ? 'camera' : 'thư viện ảnh';
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          denied ? 'Chưa có quyền truy cập $what' : 'Không lấy được ảnh',
        ),
        content: Text(
          denied
              ? 'Bạn vẫn có thể ghi mà không kèm ảnh. '
                    'Muốn đính kèm ảnh, hãy cho phép truy cập $what trong Cài đặt.'
              : 'Bạn vẫn có thể ghi mà không kèm ảnh.\n(${e.message ?? e.code})',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Đóng'),
          ),
          if (denied)
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                Device.openSettings();
              },
              child: const Text('Mở Cài đặt'),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.value;
    if (!v.isEmpty) {
      return Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox.square(
              dimension: 96,
              child: v.stored != null
                  ? PhotoThumb(v.stored!, size: 96)
                  : kIsWeb
                  // Web: pickedPath là blob URL.
                  ? Image.network(
                      v.pickedPath!,
                      fit: BoxFit.cover,
                      cacheWidth: 300,
                      errorBuilder: (_, _, _) => const MissingPhoto(),
                    )
                  : Image.file(
                      File(v.pickedPath!),
                      fit: BoxFit.cover,
                      cacheWidth: 300,
                      errorBuilder: (_, _, _) => const MissingPhoto(),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          TextButton.icon(
            onPressed: () => widget.onChanged(const PhotoSelection.none()),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Xóa ảnh'),
          ),
        ],
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        // Simulator không có camera -> ẩn nút.
        if (_hasCamera)
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _pick(ImageSource.camera),
            icon: const Icon(Icons.photo_camera_outlined),
            label: const Text('Chụp ảnh'),
          ),
        OutlinedButton.icon(
          onPressed: _busy ? null : () => _pick(ImageSource.gallery),
          icon: const Icon(Icons.photo_library_outlined),
          label: const Text('Chọn từ thư viện'),
        ),
        if (widget.onSkip != null)
          TextButton(
            onPressed: _busy ? null : widget.onSkip,
            child: const Text('Bỏ qua'),
          ),
      ],
    );
  }
}
