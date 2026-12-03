import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_pty/flutter_pty.dart';
import 'package:xterm/xterm.dart';
import 'package:fsecurity/data/modules.dart';
import 'package:fsecurity/services/session_manager.dart';

class _UnusedPty extends Fake implements Pty {}

void main() {
  test('a terminal is successful only after a clean, unstopped exit', () {
    final session = ActiveSession(
      module: kModules.first,
      pty: _UnusedPty(),
      terminal: Terminal(),
      rawOutput: StringBuffer(),
      pidFile: '/unused-test.pid',
    );
    expect(session.succeeded, isFalse);
    session.isRunning = false;
    expect(
      session.succeeded,
      isFalse,
      reason: 'Unknown exit must not imply success',
    );
    session.exitCode = 2;
    expect(
      session.succeeded,
      isFalse,
      reason: 'Shell syntax error is a failure',
    );
    session.exitCode = 0;
    expect(session.succeeded, isTrue);
    session.killed = true;
    expect(
      session.succeeded,
      isFalse,
      reason: 'A stopped session cannot claim success',
    );
  });
}
