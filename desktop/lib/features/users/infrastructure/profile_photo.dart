import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';

/// Normalize selected pictures to a small PNG. The original path and metadata
/// aren't required after the sandbox's read permission expires.
Future<Uint8List?> chooseProfilePhoto() async {
  final file = await openFile(
    acceptedTypeGroups: const [
      XTypeGroup(
        label: 'PNG, JPEG',
        extensions: ['png', 'jpg', 'jpeg'],
        uniformTypeIdentifiers: ['public.png', 'public.jpeg'],
      ),
    ],
  );
  if (file == null) return null;
  if (await file.length() > 8 * 1024 * 1024) throw const FormatException();
  return normalizeProfilePhoto(await file.readAsBytes());
}

Future<Uint8List> normalizeProfilePhoto(Uint8List bytes) async {
  if (bytes.length < 8 || bytes.length > 8 * 1024 * 1024) {
    throw const FormatException();
  }
  final header = ByteData.sublistView(bytes);
  if (header.getUint32(0) != 0x89504e47 && header.getUint16(0) != 0xffd8) {
    throw const FormatException();
  }
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      if (descriptor.width * descriptor.height > 40000000) {
        throw const FormatException();
      }
      final landscape = descriptor.width >= descriptor.height;
      final codec = await descriptor.instantiateCodec(
        targetWidth: landscape ? descriptor.width.clamp(1, 512) : null,
        targetHeight: landscape ? null : descriptor.height.clamp(1, 512),
      );
      try {
        final image = (await codec.getNextFrame()).image;
        try {
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          if (png == null) throw const FormatException();
          return Uint8List.sublistView(png);
        } finally {
          image.dispose();
        }
      } finally {
        codec.dispose();
      }
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
}
