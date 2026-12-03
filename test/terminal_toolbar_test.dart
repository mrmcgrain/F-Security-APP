import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fsecurity/widgets/terminal_toolbar.dart';

void main() {
  testWidgets('toolbar stays above IME and Ctrl+C preserves terminal focus', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final focus = FocusNode();
    addTearDown(focus.dispose);
    var interrupts = 0;
    await tester.pumpWidget(MaterialApp(theme: ThemeData(splashFactory: NoSplash.splashFactory), home: Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: AppBar(title: const Text('Terminal')),
      body: Column(children: [
        Expanded(child: TextField(focusNode: focus)),
        TerminalToolbar(
          onInterrupt: () => interrupts++,
          onDecreaseFont: () {},
          onIncreaseFont: () {},
        ),
      ]),
    )));
    await tester.showKeyboard(find.byType(TextField));
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(const ValueKey('terminal-toolbar'))).bottom,
        closeTo(500, 0.1));
    await tester.tap(find.byKey(const ValueKey('terminal-ctrl-c')));
    await tester.pump();
    expect(interrupts, 1);
    expect(focus.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('narrow toolbar keeps Ctrl+C visible and scrolls other actions', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(theme: ThemeData(splashFactory: NoSplash.splashFactory), home: Scaffold(
      body: Column(children: [
        const Expanded(child: SizedBox()),
        TerminalToolbar(
          onInterrupt: null,
          onDecreaseFont: () {},
          onIncreaseFont: () {},
          onCopy: () {},
          onStop: () {},
          onRelaunch: () {},
          showSessionControls: true,
        ),
      ]),
    )));
    final interrupt = tester.widget<TextButton>(find.byKey(const ValueKey('terminal-ctrl-c')));
    expect(interrupt.onPressed, isNull);
    expect(find.text('Ctrl+C'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('Relaunch'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
