import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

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
