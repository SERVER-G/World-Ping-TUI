#!/usr/bin/env bash
# World Ping TUI - portable offline launcher (non-interactive CLI).
# Runs with the bundled Python and Chromium; no installation needed.
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ "${1:-}" == "--doctor" ]]; then
    exec bash "$DIR/lib/doctor.sh" "$DIR"
fi

PYBIN="$DIR/app/python/bin/python3"
[[ -x "$PYBIN" ]] || { echo "world-ping-tui: bundled Python not found at $PYBIN" >&2; exit 1; }

export PLAYWRIGHT_BROWSERS_PATH="$DIR/browsers"
export PYTHONPATH="$DIR/app/site-packages"
export PYTHONUTF8=1
unset PYTHONHOME PYTHONSTARTUP 2>/dev/null || true

exec "$PYBIN" "$DIR/app/world_ping_test.py" "$@"
