import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fsecurity/widgets/fsec_terminal_view.dart';
import 'package:xterm/xterm.dart';

Future<({List<String> output, FocusNode focus})> openTerminal(
  WidgetTester tester,
) async {
  final output = <String>[];
  final terminal = Terminal(onOutput: output.add);
  final focus = FocusNode();
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    focus.dispose();
  });
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: FsecTerminalView(terminal, focusNode: focus, autofocus: true),
      ),
    ),
  );
  await tester.pump();
  await tester.tap(find.byType(FsecTerminalView));
  await tester.pump(const Duration(milliseconds: 350));
  expect(tester.testTextInput.hasAnyClients, isTrue);
  output.clear();
  return (output: output, focus: focus);
}

Future<void> insertFromKeyboard(WidgetTester tester, String text) async {
  final state = TextEditingValue.fromJSON(tester.testTextInput.editingState!);
  final edited = state.text + text;
  tester.testTextInput.updateEditingValue(
    TextEditingValue(
      text: edited,
      selection: TextSelection.collapsed(offset: edited.length),
    ),
  );
  await tester.pump();
}

Future<void> deleteFromKeyboard(WidgetTester tester) async {
  final state = TextEditingValue.fromJSON(tester.testTextInput.editingState!);
  final edited = state.text.isEmpty
      ? ''
      : state.text.substring(0, state.text.length - 1);
  tester.testTextInput.updateEditingValue(
    TextEditingValue(
      text: edited,
      selection: TextSelection.collapsed(offset: edited.length),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('soft keyboard Backspace corrects selection input', (
    tester,
  ) async {
    final fixture = await openTerminal(tester);
    await insertFromKeyboard(tester, '2x');
    await deleteFromKeyboard(tester);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(fixture.output.join(), '2x\x7f\r');
    expect(fixture.focus.hasFocus, isTrue);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('repeated soft deletes retain input and never send padding', (
    tester,
  ) async {
    final fixture = await openTerminal(tester);
    await insertFromKeyboard(tester, '127.0.0.999');
    for (var i = 0; i < 3; i++) {
      await deleteFromKeyboard(tester);
    }
    await insertFromKeyboard(tester, '1');
    expect(fixture.output.join(), '127.0.0.999\x7f\x7f\x7f1');
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('hardware Backspace sends exactly one erase per press', (
    tester,
  ) async {
    final fixture = await openTerminal(tester);
    await insertFromKeyboard(tester, '12x');
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(fixture.output.join(), '12x\x7f');
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(fixture.output.join(), '12x\x7f\x7f');
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('soft deletion works after hiding and reopening the keyboard', (
    tester,
  ) async {
    final fixture = await openTerminal(tester);
    await insertFromKeyboard(tester, 'wrong');
    fixture.focus.unfocus();
    await tester.pump();
    await tester.tap(find.byType(FsecTerminalView));
    await tester.pump(const Duration(milliseconds: 350));
    await deleteFromKeyboard(tester);
    expect(fixture.output.join(), 'wrong\x7f');
    expect(fixture.focus.hasFocus, isTrue);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('composition edits do not delete committed terminal input', (
    tester,
  ) async {
    final fixture = await openTerminal(tester);
    final state = TextEditingValue.fromJSON(tester.testTextInput.editingState!);
    final start = state.text.length;
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: '${state.text}te',
        selection: TextSelection.collapsed(offset: start + 2),
        composing: TextRange(start: start, end: start + 2),
      ),
    );
    await tester.pump();
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: '${state.text}t',
        selection: TextSelection.collapsed(offset: start + 1),
        composing: TextRange(start: start, end: start + 1),
      ),
    );
    await tester.pump();
    expect(fixture.output, isEmpty);
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: '${state.text}t',
        selection: TextSelection.collapsed(offset: start + 1),
      ),
    );
    await tester.pump();
    expect(fixture.output.join(), 't');
    await deleteFromKeyboard(tester);
    expect(fixture.output.join(), 't\x7f');
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
