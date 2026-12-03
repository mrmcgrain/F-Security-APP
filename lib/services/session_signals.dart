import 'dart:io';
import 'dart:math';
import 'nethunter_service.dart';

typedef RootRunner = Future<ProcessResult> Function(String, List<String>);

class SessionSignals {
  static String newId() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  static Map<String, String> environment(String id, String script) {
    _validate(id);
    return {
      'FSEC_SESSION_ID': id,
      'FSEC_SESSION_DIR': '/run/fsecurity/sessions/$id',
      'FSEC_TOOL_PID': '/run/fsecurity/sessions/$id/tool.pid',
      'FSEC_SCRIPT': script,
    };
  }

  static void _validate(String id) {
    if (!RegExp(r'^[0-9a-f]{32}$').hasMatch(id)) {
      throw ArgumentError('Invalid session identity');
    }
  }

  static String command(String action, String id) {
    _validate(id);
    if (action != 'interrupt' && action != 'stop') {
      throw ArgumentError('Invalid signal action');
    }
    return 'chroot ${NetHunterService.shellQuote(NetHunterService.chrootPath)}'
        ' /usr/bin/python3 ${NetHunterService.shellQuote('${NetHunterService.scriptsPath}/session-control.py')}'
        ' $action $id';
  }

  static Future<void> send(String action, String id, {RootRunner? run}) async {
    final result = await (run ?? ((exe, args) => Process.run(exe, args)))(
      'su',
      ['-c', command(action, id)],
    ).timeout(Duration(seconds: action == 'stop' ? 25 : 8));
    if (result.exitCode != 0) {
      final message = '${result.stderr}'.trim();
      throw StateError(
        message.isEmpty ? 'Could not $action this session safely.' : message,
      );
    }
  }
}
