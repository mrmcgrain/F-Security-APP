#!/usr/bin/env bash
set -euo pipefail

CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."

flutter_bin=flutter
if [[ -x .local/toolchains/flutter-linux/bin/flutter ]]; then
  flutter_bin=.local/toolchains/flutter-linux/bin/flutter
  if [[ -d .local/pub-cache ]]; then
    export PUB_CACHE="${PUB_CACHE:-$PWD/.local/pub-cache}"
  fi
  if [[ -d .local/flutter-config ]]; then
    export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$PWD/.local/flutter-config}"
  fi
fi

if ! command -v "$flutter_bin" >/dev/null; then
  printf 'Flutter is required. Add its bin directory to PATH and run this command again.\n' >&2
  exit 127
fi

exec "$flutter_bin" test --reporter expanded "$@" \
  test/project_report_import_test.dart \
  test/project_report_sqlite_test.dart \
  test/session_result_test.dart \
  test/session_controls_test.dart \
  test/terminal_input_test.dart \
  test/terminal_interrupt_test.dart \
  test/terminal_toolbar_test.dart
