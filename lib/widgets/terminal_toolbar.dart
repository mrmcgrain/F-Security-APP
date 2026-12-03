import 'package:flutter/material.dart';
import '../theme/colors.dart';

/// Terminal actions that stay at the bottom of a resizing Scaffold body.
class TerminalToolbar extends StatelessWidget {
  const TerminalToolbar({
    super.key,
    required this.onInterrupt,
    required this.onDecreaseFont,
    required this.onIncreaseFont,
    this.onCopy,
    this.onStop,
    this.onRelaunch,
    this.showSessionControls = false,
    this.showInterrupt = true,
    this.showStop = true,
  });

  final VoidCallback? onInterrupt;
  final VoidCallback onDecreaseFont;
  final VoidCallback onIncreaseFont;
  final VoidCallback? onCopy;
  final VoidCallback? onStop;
  final VoidCallback? onRelaunch;
  final bool showSessionControls;
  final bool showInterrupt;
  final bool showStop;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Material(
        key: const ValueKey('terminal-toolbar'),
        color: FColors.bgCard,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: FColors.cyan.op(0.25))),
          ),
          // Toolbar taps must not take focus from the terminal or close its IME.
          child: ExcludeFocus(
            child: Row(
              children: [
                if (showInterrupt)
                  TextButton(
                    key: const ValueKey('terminal-ctrl-c'),
                    onPressed: onInterrupt,
                    style: TextButton.styleFrom(
                      foregroundColor: FColors.cyan,
                      minimumSize: const Size(88, 48),
                      textStyle: const TextStyle(fontFamily: 'monospace'),
                    ),
                    child: const Text('Ctrl+C'),
                  ),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Decrease font size',
                          onPressed: onDecreaseFont,
                          icon: const Icon(
                            Icons.remove,
                            color: FColors.textSecondary,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Increase font size',
                          onPressed: onIncreaseFont,
                          icon: const Icon(
                            Icons.add,
                            color: FColors.textSecondary,
                          ),
                        ),
                        if (onCopy != null)
                          IconButton(
                            tooltip: 'Copy output',
                            onPressed: onCopy,
                            icon: const Icon(
                              Icons.copy_outlined,
                              color: FColors.textSecondary,
                            ),
                          ),
                        if (showSessionControls) ...[
                          if (showStop)
                            IconButton(
                              tooltip: 'Stop session',
                              onPressed: onStop,
                              icon: const Icon(
                                Icons.stop_circle_outlined,
                                color: FColors.red,
                              ),
                            ),
                          IconButton(
                            tooltip: 'Relaunch',
                            onPressed: onRelaunch,
                            icon: const Icon(
                              Icons.refresh,
                              color: FColors.cyan,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
