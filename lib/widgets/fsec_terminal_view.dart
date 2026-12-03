import 'package:xterm/xterm.dart';

/// Shared terminal input policy for Android keyboards that send editing updates
/// for Backspace instead of a hardware key event.
class FsecTerminalView extends TerminalView {
  const FsecTerminalView(
    super.terminal, {
    super.key,
    super.controller,
    super.theme,
    super.textStyle,
    super.focusNode,
    super.autofocus,
    super.backgroundOpacity,
    super.padding,
    super.readOnly,
  }) : super(deleteDetection: true);
}
