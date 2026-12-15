#!/usr/bin/env bash
# Offline verification of the assembled portable bundle.
# Usage: WITH_TTY=1 bash build/test-package.sh <bundle-dir> [fixtures-dir]
set -euo pipefail
BUNDLE="${1:?usage: test-package.sh <bundle-dir> [fixtures-dir]}"
FIXTURES="${2:+$(realpath -m "$2")}"
cd "$BUNDLE"

log() { printf '[verify] %s\n' "$*"; }
die() { printf '[verify] ERROR: %s\n' "$*" >&2; exit 1; }

log "launcher help"
./run-cli.sh --help >/dev/null
log "TUI self-test (offline parser checks)"
./run-tui.sh --self-test
log "CLI self-test (offline parser and output checks)"
./run-cli.sh --self-test --format json >/dev/null

if [[ -n "$FIXTURES" && -f "$FIXTURES/tables.json" ]]; then
    log "CLI recovery from saved tables fixture"
    ./run-cli.sh --from-tables "$FIXTURES/tables.json" --format json \
        | ./app/python/bin/python3 -c 'import json,sys; d=json.load(sys.stdin); assert d["complete"] and d["server_count"] == 6; assert all(r["sample_count"] == 10 for r in d["results"])'
else
    log "tables.json fixture not provided; skipping recovery test"
fi

log "bundled Chromium launch test (offline about:blank)"
PLAYWRIGHT_BROWSERS_PATH="$PWD/browsers" \
PYTHONPATH="$PWD/app/site-packages" \
PYTHONUTF8=1 \
./app/python/bin/python3 - <<'EOF'
from playwright.sync_api import sync_playwright
with sync_playwright() as pw:
    browser = pw.chromium.launch(headless=True)
    try:
        page = browser.new_page()
        page.goto("about:blank")
        assert page.evaluate("1 + 1") == 2
    finally:
        browser.close()
print("bundled Chromium launched and evaluated JavaScript")
EOF

log "doctor diagnostics"
./run-tui.sh --doctor


if [[ "${WITH_TTY:-0}" == "1" && -n "$FIXTURES" && -f "$FIXTURES/demo.html" ]] \
        && command -v tmux >/dev/null 2>&1; then
    log "offline demo replay in a real TTY (tmux)"
    EC="$PWD/.demo-exit"
    LOG="$PWD/.demo-log"
    rm -f "$EC"
    tmux kill-session -t wpt-verify 2>/dev/null || true
    tmux new-session -d -s wpt-verify -x 120 -y 40 \
        "./run-tui.sh --demo-html '$FIXTURES/demo.html' --log '$LOG' --output-dir /tmp; echo \$? > '$EC'"
    sleep 25
    tmux send-keys -t wpt-verify q 2>/dev/null || true
    for _ in $(seq 1 30); do [[ -f "$EC" ]] && break; sleep 1; done
    tmux kill-session -t wpt-verify 2>/dev/null || true
    rc=$(cat "$EC" 2>/dev/null || echo timeout)
    [[ "$rc" == "0" ]] || die "TUI demo replay did not exit cleanly (exit=$rc)"
    rm -f "$EC"
    log "demo replay completed and exited cleanly"
else
    log "TTY demo replay skipped (WITH_TTY!=1, no tmux, or no fixture)"
fi

log "all bundle tests passed"
