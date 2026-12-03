import 'dart:io';
import 'nethunter_service.dart';

class TerminalInterrupt {
  static Future<void> send({
    required String script,
    required String pidFile,
    required void Function() writeCtrlC,
    Future<ProcessResult> Function(String, List<String>)? run,
  }) async {
    if (script != 'scripts/wifite.sh') {
      writeCtrlC();
      return;
    }
    final state = '/tmp/${pidFile.split('/').last}.tool';
    final command =
        'chroot ${NetHunterService.shellQuote(NetHunterService.chrootPath)}'
        ' /bin/bash ${NetHunterService.shellQuote('${NetHunterService.scriptsPath}/interrupt.sh')}'
        ' ${NetHunterService.shellQuote(state)}';
    final result = await (run ?? ((exe, args) => Process.run(exe, args)))(
      'su',
      ['-c', command],
    );
    if (result.exitCode == 75) {
      // Setup prompts run before run_fg publishes Wifite's process identity.
      writeCtrlC();
    } else if (result.exitCode != 0) {
      // Never broadcast Ctrl+C after a stale PID, helper or permission failure.
      throw StateError(
        'Could not interrupt Wifite safely. Try again or use Stop.',
      );
    }
  }
}
