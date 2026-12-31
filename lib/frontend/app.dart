import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:csv/csv.dart';
import 'package:pdf/widgets.dart' as pw;

import 'api_client.dart';
import 'core/frontend_log.dart';
import 'platform/file_actions.dart' as files;

part 'app/shell.dart';
part 'theme/design_tokens.dart';
part 'screens/home_screen.dart';
part 'screens/orders_screen.dart';
part 'screens/stock_screen.dart';
part 'screens/history_stats_screens.dart';
part 'screens/settings_screen.dart';
part 'dialogs/bar_dialogs.dart';
part 'widgets/bar_widgets.dart';

Future<T?> showStarkDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  Color barrierColor = Colors.transparent,
}) {
  final appTheme = Theme.of(context);
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: 'Fermer la fenêtre',
    barrierColor: barrierColor,
    transitionDuration: const Duration(milliseconds: 170),
    pageBuilder: (dialogContext, _, _) => Theme(
      data: appTheme,
      child: SafeArea(child: Center(child: builder(dialogContext))),
    ),
    transitionBuilder: (context, animation, secondaryAnimation, child) =>
        FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
          child: ScaleTransition(
            scale: Tween<double>(begin: .97, end: 1).animate(
              CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
            ),
            child: child,
          ),
        ),
  );
}
