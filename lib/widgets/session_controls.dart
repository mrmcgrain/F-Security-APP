import 'package:flutter/material.dart';

class SessionControls extends StatelessWidget {
  final bool running;
  final bool busy;
  final VoidCallback onInterrupt;
  final VoidCallback onStop;
  const SessionControls({
    super.key,
    required this.running,
    required this.busy,
    required this.onInterrupt,
    required this.onStop,
  });
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    child: Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            key: const ValueKey('session-ctrl-c'),
            onPressed: running && !busy ? onInterrupt : null,
            icon: const Icon(Icons.keyboard, size: 18),
            label: const Text('Ctrl+C'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton.icon(
            key: const ValueKey('session-stop'),
            onPressed: running && !busy ? onStop : null,
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            icon: const Icon(Icons.stop, size: 18),
            label: Text(busy ? 'Working...' : 'Stop'),
          ),
        ),
      ],
    ),
  );
}
