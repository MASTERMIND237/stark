import 'dart:io';

import 'package:shelf/shelf_io.dart' as shelf_io;

import 'package:stark/backend/api_server.dart';
import 'package:stark/backend/bar_service.dart';
import 'package:stark/backend/database.dart';

Future<void> main() async {
  final dataPath = Platform.environment['STARK_DB_PATH'] ?? 'stark.sqlite';
  final port = int.tryParse(Platform.environment['STARK_PORT'] ?? '') ?? 8080;
  final database = BarDatabase(dataPath);
  final server = await shelf_io.serve(BarApi(BarService(database)).handler, InternetAddress.anyIPv4, port);
  print('Stark backend prêt sur http://${server.address.address}:$port');
  ProcessSignal.sigint.watch().listen((_) async {
    await server.close();
    database.close();
    exit(0);
  });
}
