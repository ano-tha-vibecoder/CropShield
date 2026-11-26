// Offline crash log. Uncaught errors are appended to a small text file on
// the phone; nothing is sent anywhere. The farmer can choose to share it
// from About (e.g. over WhatsApp) when something goes wrong.

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class CrashLog {
  CrashLog._(this.file);

  final File file;

  /// Older entries are dropped once the log passes this size.
  static const maxBytes = 64 * 1024;

  static CrashLog? instance;

  /// Hooks Flutter and platform errors. Call once, before runApp.
  static Future<void> install() async {
    final dir = await getApplicationSupportDirectory();
    final log = CrashLog._(File(p.join(dir.path, 'crash_log.txt')));
    instance = log;

    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      log.record(details.exception, details.stack, context: details.context?.toString());
      previous?.call(details);
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      log.record(error, stack);
      return false; // keep the default handling too
    };
  }

  /// Appends one entry. Never throws: a broken log must not crash the app.
  void record(Object error, StackTrace? stack, {String? context}) {
    try {
      final entry = StringBuffer()
        ..writeln('--- ${DateTime.now().toIso8601String()}')
        ..writeln(context == null ? '$error' : '$context: $error');
      if (stack != null) {
        // The top frames are enough to find the bug and keep the file small.
        entry.writeln(stack.toString().split('\n').take(12).join('\n'));
      }
      var text = (file.existsSync() ? file.readAsStringSync() : '') + entry.toString();
      if (text.length > maxBytes) text = text.substring(text.length - maxBytes);
      file.writeAsStringSync(text, flush: true);
    } catch (_) {}
  }

  bool get hasEntries => file.existsSync() && file.lengthSync() > 0;

  void clear() {
    try {
      if (file.existsSync()) file.deleteSync();
    } catch (_) {}
  }
}
