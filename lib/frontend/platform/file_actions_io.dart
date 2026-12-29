import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:file_selector/file_selector.dart';
import 'package:image/image.dart' as img;

import 'file_actions.dart';

Future<PickedLocalFile?> pickFileBytes(List<String> extensions) async {
  final file = await openFile(
    acceptedTypeGroups: [XTypeGroup(label: 'Fichier', extensions: extensions)],
  );
  if (file == null) return null;
  return PickedLocalFile(file.name, await file.readAsBytes());
}

Future<String?> pickAndPrepareImage() async {
  final file = await openFile(
    acceptedTypeGroups: [
      const XTypeGroup(
        label: 'Images',
        extensions: ['png', 'jpg', 'jpeg', 'webp'],
      ),
    ],
  );
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  if (bytes.length > 8 * 1024 * 1024) {
    throw const FormatException('L’image d’origine ne doit pas dépasser 8 Mo.');
  }
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw const FormatException('Cette image ne peut pas être lue.');
  }
  final oriented = img.bakeOrientation(decoded);
  final scale = math.min(1.0, 900 / math.max(oriented.width, oriented.height));
  final resized = img.copyResize(
    oriented,
    width: math.max(1, (oriented.width * scale).round()),
    height: math.max(1, (oriented.height * scale).round()),
  );
  final compressed = img.encodeJpg(resized, quality: 82);
  if (compressed.length > 3 * 1024 * 1024) {
    throw const FormatException(
      'L’image compressée dépasse la limite de 3 Mo.',
    );
  }
  return 'data:image/jpeg;base64,${base64Encode(compressed)}';
}

Future<String?> cropImageDataUrl(String? source, double zoom) async {
  if (source == null || source.isEmpty || zoom <= 1) return source;
  final comma = source.indexOf(',');
  if (comma < 0) return source;
  final decoded = img.decodeImage(base64Decode(source.substring(comma + 1)));
  if (decoded == null) return source;
  final image = img.bakeOrientation(decoded);
  const targetAspect = 1.35;
  var cropWidth = math.min(image.width, image.height * targetAspect) / zoom;
  var cropHeight = cropWidth / targetAspect;
  if (cropHeight > image.height) {
    cropHeight = image.height / zoom;
    cropWidth = cropHeight * targetAspect;
  }
  final cropped = img.copyCrop(
    image,
    x: ((image.width - cropWidth) / 2).round(),
    y: ((image.height - cropHeight) / 2).round(),
    width: cropWidth.round(),
    height: cropHeight.round(),
  );
  final output = img.copyResize(
    cropped,
    width: 900,
    height: (900 / targetAspect).round(),
  );
  return 'data:image/jpeg;base64,${base64Encode(img.encodeJpg(output, quality: 84))}';
}

Future<void> saveBytes(
  List<int> bytes,
  String filename,
  String mimeType,
) async {
  final extension = filename.contains('.') ? filename.split('.').last : '';
  final location = await getSaveLocation(
    suggestedName: filename,
    acceptedTypeGroups: [
      XTypeGroup(label: 'Fichier', extensions: [extension]),
    ],
  );
  if (location == null) return;
  await File(location.path).writeAsBytes(bytes, flush: true);
}
