import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fsecurity/services/session_signals.dart';
import 'package:fsecurity/widgets/session_controls.dart';

void main() {
  test('independent sessions get unique validated records', () {
    final a = SessionSignals.newId(), b = SessionSignals.newId();
    expect(a, matches(RegExp(r'^[0-9a-f]{32}$')));
    expect(a, isNot(b));
    expect(
      SessionSignals.environment(a, 'scripts/wifite.sh')['FSEC_TOOL_PID'],
      '/run/fsecurity/sessions/$a/tool.pid',
    );
    expect(
      SessionSignals.environment(a, 'scripts/wifite.sh')['FSEC_TOOL_PID'],
      isNot(SessionSignals.environment(b, 'scripts/nmap.sh')['FSEC_TOOL_PID']),
    );
  });
  test(
    'root command binds action to one session, no shared pid or group kill',
    () {
      final a = 'a' * 32, b = 'b' * 32;
      expect(SessionSignals.command('interrupt', a), contains('interrupt $a'));
      expect(SessionSignals.command('stop', b), contains('stop $b'));
      expect(
        SessionSignals.command('interrupt', a),
        isNot(contains('.fsec_tool.pid')),
      );
      expect(
        () => SessionSignals.command('stop', '../other'),
        throwsArgumentError,
      );
    },
  );
  test(
    'failed identity validation reports failure without a PTY fallback',
    () async {
      final calls = <List<String>>[];
      await expectLater(
        SessionSignals.send(
          'interrupt',
          'a' * 32,
          run: (exe, args) async {
            calls.add(args);
            return ProcessResult(1, 74, '', 'Stale identity');
          },
        ),
        throwsStateError,
      );
      expect(calls, hasLength(1));
    },
  );
  testWidgets('Ctrl+C and Stop are visible and invoke different actions', (
    tester,
  ) async {
    var interrupted = 0, stopped = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(splashFactory: NoSplash.splashFactory),
        home: Scaffold(
          body: SessionControls(
            running: true,
            busy: false,
            onInterrupt: () => interrupted++,
            onStop: () => stopped++,
          ),
        ),
      ),
    );
    expect(find.text('Ctrl+C'), findsOneWidget);
    expect(find.text('Stop'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('session-ctrl-c')));
    expect(interrupted, 1);
    expect(stopped, 0);
    await tester.tap(find.byKey(const ValueKey('session-stop')));
    expect(interrupted, 1);
    expect(stopped, 1);
  });
  testWidgets('busy and completed sessions cannot send signals', (
    tester,
  ) async {
    var calls = 0;
    for (final status in [(true, true), (false, false)]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(splashFactory: NoSplash.splashFactory),
          home: Scaffold(
            body: SessionControls(
              running: status.$1,
              busy: status.$2,
              onInterrupt: () => calls++,
              onStop: () => calls++,
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('session-ctrl-c')));
      await tester.tap(find.byKey(const ValueKey('session-stop')));
    }
    expect(calls, 0);
  });
}
