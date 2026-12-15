import 'package:flutter/foundation.dart';

class FrontendLog {
  static void info(String message, [Object? details]) {
    debugPrintSynchronously(
      '[UI] $message${details == null ? '' : ' · $details'}',
    );
  }

  static void error(String message, Object error, [StackTrace? stack]) {
    debugPrintSynchronously('[ERROR] $message · $error');
    if (stack != null) debugPrintSynchronously('[ERROR][STACK] $stack');
  }
}
