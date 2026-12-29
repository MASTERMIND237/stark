import 'dart:io';
import 'dart:isolate';

import 'package:shelf/shelf_io.dart' as shelf_io;

import '../backend/automatic_backup.dart';
import '../backend/api_server.dart';
import '../backend/bar_service.dart';
import '../backend/database.dart';

Future<void> startLocalBackend() async {
  if (!Platform.isWindows) return;

  final appData =
      Platform.environment['LOCALAPPDATA'] ??
      Platform.environment['APPDATA'] ??
      Directory.current.path;
  final dataDirectory = Directory('$appData${Platform.pathSeparator}Stark');
  await dataDirectory.create(recursive: true);
  final ready = ReceivePort();
  final errors = ReceivePort();
  final isolate = await Isolate.spawn<List<Object>>(
    _serveBackend,
    [
      ready.sendPort,
      '${dataDirectory.path}${Platform.pathSeparator}stark.sqlite',
    ],
    onError: errors.sendPort,
    errorsAreFatal: true,
  );
  errors.listen((message) {
    stderr.writeln('[BACKEND] $message');
  });

  try {
    final result = await ready.first.timeout(const Duration(seconds: 15));
    if (result is Map && result['error'] != null) {
      isolate.kill(priority: Isolate.immediate);
      throw StateError('${result['error']}');
    }
    stdout.writeln('[BACKEND] Stark prêt sur http://127.0.0.1:8080');
  } finally {
    ready.close();
    errors.close();
  }
}

Future<void> _serveBackend(List<Object> args) async {
  final sendPort = args[0] as SendPort;
  final databasePath = args[1] as String;
  BarDatabase? database;
  try {
    database = BarDatabase(databasePath);
    final service = BarService(database);
    AutomaticBackupScheduler(service, databasePath).start();
    final server = await shelf_io.serve(
      BarApi(service).handler,
      InternetAddress.loopbackIPv4,
      8080,
    );
    stdout.writeln(
      '[BACKEND] Écoute sur ${server.address.address}:${server.port}',
    );
    sendPort.send({'ready': true});
  } catch (error) {
    database?.close();
    sendPort.send({'error': 'Démarrage du backend impossible : $error'});
  }
}
