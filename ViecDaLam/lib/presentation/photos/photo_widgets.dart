import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';

/// Ảnh từ đường dẫn tương đối; file bị mất thì hiện biểu tượng thay vì crash.
class StoredPhoto extends ConsumerWidget {
  const StoredPhoto(
    this.relativePath, {
    super.key,
    this.fit = BoxFit.cover,
    this.cacheWidth,
  });

  final String relativePath;
  final BoxFit fit;
  final int? cacheWidth;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (kIsWeb) {
      final bytes = ref.watch(photoBytesProvider(relativePath));
      return bytes.when(
        data: (b) => b == null
            ? const MissingPhoto()
            : Image.memory(
                b,
                fit: fit,
                cacheWidth: cacheWidth,
                errorBuilder: (_, _, _) => const MissingPhoto(),
              ),
        loading: () => const SizedBox.shrink(),
        error: (_, _) => const MissingPhoto(),
      );
    }
    final base = ref.watch(photoBaseDirProvider).valueOrNull;
    if (base == null) return const SizedBox.shrink();
    return Image.file(
      File('$base/$relativePath'),
      fit: fit,
      cacheWidth: cacheWidth,
      errorBuilder: (_, _, _) => const MissingPhoto(),
    );
  }
}

class MissingPhoto extends StatelessWidget {
  const MissingPhoto({super.key});

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Theme.of(context).colorScheme.surfaceContainerHighest,
    child: const Center(child: Icon(Icons.broken_image_outlined)),
  );
}

/// Ảnh thu nhỏ bo góc, bấm để xem toàn màn hình.
class PhotoThumb extends StatelessWidget {
  const PhotoThumb(this.relativePath, {super.key, this.size = 56});
  final String relativePath;
  final double size;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => openPhotoViewer(context, relativePath),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox.square(
          dimension: size,
          child: StoredPhoto(relativePath, cacheWidth: (size * 3).round()),
        ),
      ),
    );
  }
}

void openPhotoViewer(BuildContext context, String relativePath) {
  Navigator.of(context).push(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
        ),
        body: InteractiveViewer(
          maxScale: 5,
          child: Center(child: StoredPhoto(relativePath, fit: BoxFit.contain)),
        ),
      ),
    ),
  );
}
