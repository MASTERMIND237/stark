import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'bar_service.dart';

class AutomaticBackupScheduler {
  AutomaticBackupScheduler(this.service, this.databasePath);

  final BarService service;
  final String databasePath;
  Timer? _timer;
  bool _running = false;

  void start() {
    if (_timer != null) return;
    unawaited(runIfDue());
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      unawaited(runIfDue());
    });
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> runIfDue() async {
    if (_running) return;
    _running = true;
    try {
      final settings = service.settings();
      final frequency = settings['backupFrequency'];
      if (frequency != 'daily' && frequency != 'weekly') return;
      final lastText = settings['lastAutomaticBackupAt'] as String? ?? '';
      final last = DateTime.tryParse(lastText);
      final interval = frequency == 'daily'
          ? const Duration(days: 1)
          : const Duration(days: 7);
      final now = DateTime.now().toUtc();
      if (last != null && now.difference(last) < interval) return;

      final database = File(databasePath).absolute;
      final directory = Directory(
        '${database.parent.path}${Platform.pathSeparator}backups',
      );
      await directory.create(recursive: true);
      final stamp = now.toIso8601String().replaceAll(':', '-').split('.').first;
      final backupFile = File(
        '${directory.path}${Platform.pathSeparator}stark-auto-$stamp.json',
      );
      final partial = File('${backupFile.path}.partial');
      await partial.writeAsString(
        const JsonEncoder.withIndent('  ').convert(service.createBackup()),
        flush: true,
      );
      await partial.rename(backupFile.path);
      service.markAutomaticBackup(now);
      stdout.writeln(
        '[BACKUP] Sauvegarde automatique créée : ${backupFile.path}',
      );
    } catch (error, stack) {
      stderr.writeln('[BACKUP] Sauvegarde automatique impossible : $error');
      stderr.writeln(stack);
    } finally {
      _running = false;
    }
  }
}
