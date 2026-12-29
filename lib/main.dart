import 'package:flutter/material.dart';

import 'frontend/app.dart';
import 'platform/backend_bootstrap.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await startLocalBackend();
  } catch (error, stack) {
    debugPrint('[STARTUP] Backend local impossible à démarrer : $error');
    debugPrintStack(stackTrace: stack);
    runApp(_StartupFailure(error: error));
    return;
  }
  runApp(const StarkApp());
}

class _StartupFailure extends StatelessWidget {
  const _StartupFailure({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: SelectableText(
            'Stark n’a pas pu démarrer son backend local.\n\n$error\n\n'
            'Vérifie que le port 8080 est libre puis relance Stark.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    ),
  );
}

// Kept as an entry point for existing Flutter tooling and project references.
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => const StarkApp();
}
