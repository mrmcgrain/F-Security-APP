import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:fsecurity/services/terminal_interrupt.dart';

void main() {
  test(
    'Wifite uses a session-specific positive PID helper, without PTY broadcast',
    () async {
      var broadcasts = 0;
      String? command;
      await TerminalInterrupt.send(
        script: 'scripts/wifite.sh',
        pidFile: '/data/local/tmp/fsec_123.pid',
        writeCtrlC: () => broadcasts++,
        run: (exe, args) async {
          expect(exe, 'su');
          command = args.last;
          return ProcessResult(1, 0, '', '');
        },
      );
      expect(broadcasts, 0);
      expect(command, contains('/tmp/fsec_123.pid.tool'));
      expect(command, contains('/root/f-security/interrupt.sh'));
      expect(command, isNot(contains('.fsec_tool.pid')));
    },
  );
  test('setup prompt retains normal Ctrl+C', () async {
    var broadcasts = 0;
    await TerminalInterrupt.send(
      script: 'scripts/wifite.sh',
      pidFile: '/data/local/tmp/fsec_123.pid',
      writeCtrlC: () => broadcasts++,
      run: (exe, args) async => ProcessResult(1, 75, '', ''),
    );
    expect(broadcasts, 1);
  });
  test(
    'stale PID and root failure never fall back to group interrupt',
    () async {
      for (final code in [1, 74, 127]) {
        var broadcasts = 0;
        await expectLater(
          TerminalInterrupt.send(
            script: 'scripts/wifite.sh',
            pidFile: '/data/local/tmp/fsec_123.pid',
            writeCtrlC: () => broadcasts++,
            run: (exe, args) async => ProcessResult(1, code, '', ''),
          ),
          throwsStateError,
        );
        expect(broadcasts, 0);
      }
    },
  );
  test('other tools keep ordinary terminal interrupts', () async {
    var broadcasts = 0;
    await TerminalInterrupt.send(
      script: 'scripts/nmap.sh',
      pidFile: '/data/local/tmp/fsec_456.pid',
      writeCtrlC: () => broadcasts++,
      run: (exe, args) async => throw StateError('must not launch helper'),
    );
    expect(broadcasts, 1);
  });
}
