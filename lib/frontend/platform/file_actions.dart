import 'dart:typed_data';

import 'file_actions_stub.dart'
    if (dart.library.html) 'file_actions_web.dart'
    if (dart.library.io) 'file_actions_io.dart'
    as platform;

class PickedLocalFile {
  const PickedLocalFile(this.name, this.bytes);

  final String name;
  final Uint8List bytes;
}

Future<PickedLocalFile?> pickFileBytes(List<String> extensions) =>
    platform.pickFileBytes(extensions);

Future<String?> pickAndPrepareImage() => platform.pickAndPrepareImage();

Future<String?> cropImageDataUrl(String? source, double zoom) =>
    platform.cropImageDataUrl(source, zoom);

Future<void> saveBytes(List<int> bytes, String filename, String mimeType) =>
    platform.saveBytes(bytes, filename, mimeType);
