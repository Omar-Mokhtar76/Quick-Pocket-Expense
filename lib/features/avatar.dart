import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import '../core/ui.dart';

const _limit = 100000;

Uint8List compressAvatar(Uint8List bytes) {
  final decoded = img.decodeImage(bytes, frame: 0);
  if (decoded == null) throw const FormatException();
  final size = min(256, min(decoded.width, decoded.height));
  final cropped = img.copyResizeCropSquare(
    img.bakeOrientation(decoded),
    size: size,
    interpolation: img.Interpolation.linear,
  );
  // Copy pixels only. Do not retain EXIF, GPS or embedded thumbnails.
  final clean = img.Image(width: size, height: size);
  img.fill(clean, color: img.ColorRgb8(233, 223, 255));
  img.compositeImage(clean, cropped);
  for (final quality in [90, 80, 65, 45]) {
    final jpeg = img.encodeJpg(clean, quality: quality);
    if (jpeg.length <= _limit) return jpeg;
  }
  throw const FormatException();
}

Future<Uint8List?> _pick() async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 512,
    maxHeight: 512,
    requestFullMetadata: false,
  );
  if (file == null) return null;
  if (await file.length() > 16 * 1024 * 1024) throw const FormatException();
  return compute(compressAvatar, await file.readAsBytes());
}

Uint8List? _decode(Object? value) {
  if (value is String && value.isNotEmpty && value.length <= 133336) {
    try {
      final bytes = base64Decode(value);
      if (bytes.length <= _limit) return bytes;
    } on FormatException {
      return null;
    }
  }
  return null;
}

class _Portrait extends StatelessWidget {
  const _Portrait(this.bytes, this.size);
  final Uint8List? bytes;
  final double size;

  @override
  Widget build(BuildContext context) {
    final night = Theme.of(context).brightness == Brightness.dark;
    final fallback = ColoredBox(
      color: night ? const Color(0xff392e59) : lilac,
      child: Icon(
        Icons.person_rounded,
        size: size * .72,
        color: night ? const Color(0xffc4adff) : violet,
      ),
    );
    return ClipOval(
      child: SizedBox.square(
        dimension: size,
        child: bytes == null
            ? fallback
            : Image.memory(
                bytes!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }
}

typedef AvatarSave = Future<void> Function(String?);

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar(this.value, {super.key, this.save, this.pick = _pick});
  final Object? value;
  final AvatarSave? save;
  final Future<Uint8List?> Function() pick;

  @override
  Widget build(BuildContext context) {
    final bytes = _decode(value);
    if (save == null) return _Portrait(bytes, 48);
    final label = t('Change profile picture', 'تغيير صورة الملف الشخصي');
    return Tooltip(
      message: label,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => _Editor(bytes, value != null, save!, pick),
        ),
        child: Stack(
          children: [
            _Portrait(bytes, 80),
            Positioned(
              bottom: 0,
              right: 0,
              child: CircleAvatar(
                radius: 14,
                backgroundColor: Theme.of(context).brightness == Brightness.dark
                    ? const Color(0xff7865e8)
                    : purple,
                child: Icon(
                  Icons.camera_alt_rounded,
                  color: Colors.white,
                  size: 17,
                  semanticLabel: label,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Editor extends StatefulWidget {
  const _Editor(this.original, this.hasValue, this.save, this.pick);
  final Uint8List? original;
  final bool hasValue;
  final AvatarSave save;
  final Future<Uint8List?> Function() pick;
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  late Uint8List? preview = widget.original;
  bool busy = false, changed = false;
  String? error;

  Future<void> run(bool saving) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (saving) {
        await widget
            .save(preview == null ? null : base64Encode(preview!))
            .timeout(const Duration(seconds: 20));
        if (mounted) Navigator.of(context).pop();
      } else {
        final result = await widget.pick();
        if (!mounted || result == null) return;
        preview = result;
        changed = true;
      }
    } catch (_) {
      error = saving
          ? t(
              'Save not confirmed. Check your connection and try again.',
              'لم يتم تأكيد الحفظ. تحقق من الاتصال وحاول مجدداً.',
            )
          : t(
              'Cannot open this image. Try another photo.',
              'تعذر فتح الصورة. اختر صورة أخرى.',
            );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: AlertDialog(
      scrollable: true,
      title: Text(t('Profile picture', 'صورة الملف الشخصي')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Portrait(preview, 128),
          const SizedBox(height: 16),
          if (busy) const LinearProgressIndicator(),
          if (error != null)
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          TextButton.icon(
            onPressed: busy ? null : () => run(false),
            icon: const Icon(Icons.photo_library_outlined),
            label: Text(t('Choose from gallery', 'اختيار من المعرض')),
          ),
          if (preview != null || (widget.hasValue && !changed))
            TextButton(
              onPressed: busy
                  ? null
                  : () => setState(() {
                      preview = null;
                      changed = widget.hasValue;
                      error = null;
                    }),
              child: Text(t('Remove picture', 'إزالة الصورة')),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: Text(t('Cancel', 'إلغاء')),
        ),
        FilledButton(
          onPressed: busy || !changed ? null : () => run(true),
          child: Text(t('Save', 'حفظ')),
        ),
      ],
    ),
  );
}
