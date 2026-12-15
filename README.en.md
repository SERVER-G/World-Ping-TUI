# World Ping TUI

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
![Platform](https://img.shields.io/badge/Platform-Linux-blue)
![Python](https://img.shields.io/badge/Python-3.9%2B-3776AB)
![GitHub Release](https://img.shields.io/github/v/release/SERVER-G/World-Ping-TUI)
[![CI](https://github.com/SERVER-G/World-Ping-TUI/actions/workflows/ci.yml/badge.svg)](https://github.com/SERVER-G/World-Ping-TUI/actions/workflows/ci.yml)

[日本語](README.md) · [Documentation (Japanese)](docs/usage.md)

An unofficial htop/btop-style Linux terminal interface for [Meter.net World Ping Test](https://www.meter.net/tools/world-ping-test/). It runs the website's own measurement code in headless Chromium and displays live WebSocket message round-trip times, not ICMP ping. The server inventory is obtained dynamically from the website.

## Features

- Live grid and detail views, latency colors, adaptive layout, Unicode or ASCII borders.
- Minimum, average, maximum, and individual RTT samples; server metadata when available.
- Single and repeating scans, isolated worker processes, watchdog and diagnostic logs.
- Interactive sorting, selection, CSV export, and offline replay.
- A separate non-interactive CLI supporting table, CSV, TSV and JSON output.

## Portable bundle (single download)

A fully offline bundle is published on the Releases page: no Python setup, no virtual environment, and no network access needed for installation. Unpack and run.

```bash
tar xzf world-ping-tui-v3.1.0-linux-x86_64.tar.gz
cd world-ping-tui
./run-tui.sh
```

It ships Python 3.12, Playwright and Chromium. Requires Linux x86_64 with glibc 2.17+; run `./run-tui.sh --doctor` if shared libraries are missing on minimal distributions. See [the bundle guide](build/README-bin.md) for details.

## Install and run

On a Playwright-supported Linux distribution (Ubuntu/Debian example), use Python 3.9+ (3.11+ recommended) and a terminal with curses support.

```bash
sudo apt update
sudo apt install -y python3 python3-venv
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
python -m playwright install --with-deps chromium
chmod +x world-ping-tui.sh world-ping-test.sh
./world-ping-tui.sh
```

```bash
./world-ping-tui.sh --interval 60     # wait 60 s after each scan before repeating
./world-ping-test.sh --format csv --timeout 300 > results.csv
bash tests/smoke.sh                   # offline checks; no browser required
./world-ping-tui.sh --demo-html tests/fixtures/demo.html
```

Keys: arrows / PageUp / PageDown / Home / End to navigate, Tab to switch views, O to sort, R to restart or resume, X to stop or pause, S to export CSV, Q or Esc to quit. The `SINGLE`, `AUTO` and `PAUSED` indicators identify the scan mode. Use `--help` on either script for all options.

## Limitations

The tool depends on the site's internal DOM and JavaScript state, which can change. It does not run ICMP ping, force IPv4/IPv6, or provide an official API. Server metadata is supplied by the site. The number of servers may vary. Repeated scans should be used responsibly and in accordance with the service's applicable conditions. The service and measurement endpoints receive your source IP address.

Offline fixtures are synthetic. No Meter.net page source, images, or private measurement logs are redistributed. This project is not affiliated with or endorsed by Meter.net. 

## License

This project is licensed under the [MIT License](LICENSE).

Copyright (c) 2026 SERVER-G Group.
