#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
bash -n world-ping-tui.sh
bash -n world-ping-test.sh
./world-ping-tui.sh --self-test
./world-ping-test.sh --self-test --format json >/dev/null
./world-ping-test.sh --from-tables tests/fixtures/tables.json --format json | "${PYTHON:-python3}" -c 'import json,sys; d=json.load(sys.stdin); assert d["complete"] and d["server_count"] == 6; assert all(r["sample_count"] == 10 for r in d["results"])'
./world-ping-tui.sh --help >/dev/null
./world-ping-test.sh --help >/dev/null
printf 'Offline smoke tests passed.\n'
