import 'file_actions.dart';

Future<PickedLocalFile?> pickFileBytes(List<String> extensions) async => null;

Future<String?> pickAndPrepareImage() async => null;

Future<String?> cropImageDataUrl(String? source, double zoom) async => source;

Future<void> saveBytes(
  List<int> bytes,
  String filename,
  String mimeType,
) async {}
