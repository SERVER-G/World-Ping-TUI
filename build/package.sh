#!/usr/bin/env bash
# Assemble the fully offline portable bundle (Linux x86_64):
# bundled Python + Playwright + Chromium, no network access needed at runtime.
#
# Usage: VERSION=v3.1.0 bash build/package.sh [output-dir]
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"

OUT_DIR="${1:-build/dist}"
mkdir -p "$OUT_DIR"
OUT_DIR="$(cd "$OUT_DIR" && pwd)"

VERSION="${VERSION:-$(git -C "$ROOT" describe --tags --abbrev=0 2>/dev/null || echo dev)}"
BUNDLE_NAME="world-ping-tui"
STAGE="$OUT_DIR/$BUNDLE_NAME"

PBS_TAG="20261211"
PBS_FILE="cpython-3.12.16+20261211-x86_64-unknown-linux-gnu-install_only.tar.gz"
PBS_URL="https://github.com/astral-sh/python-build-standalone/releases/download/${PBS_TAG}/${PBS_FILE}"
PLAYWRIGHT_VERSION="${PLAYWRIGHT_VERSION:-1.66.0}"

log() { printf '[bundle] %s\n' "$*"; }
die() { printf '[bundle] ERROR: %s\n' "$*" >&2; exit 1; }

log "target version: $VERSION"
log "output: $STAGE"

rm -rf "$STAGE"
mkdir -p "$STAGE/app" "$STAGE/browsers" "$STAGE/lib" "$STAGE/THIRD-PARTY-NOTICES/python-packages"

log "[1/7] extracting embedded Python sources"
python3 "$ROOT/build/extract.py" --out "$STAGE/app" --root "$ROOT"

log "[2/7] fetching standalone Python ($PBS_TAG)"
CACHE="$OUT_DIR/cache"
mkdir -p "$CACHE"
PY_TARBALL="$CACHE/$PBS_FILE"
if [[ ! -f "$PY_TARBALL" ]]; then
    curl -fL --retry 3 -o "$PY_TARBALL" "$PBS_URL"
fi
rm -rf "$CACHE/python"
mkdir -p "$CACHE/python"
tar -xzf "$PY_TARBALL" -C "$CACHE/python"
PYBIN="$CACHE/python/python/bin/python3"
[[ -x "$PYBIN" ]] || die "bundled Python binary not found at $PYBIN"
"$PYBIN" -c 'import curses, json, ssl; import sys; print("python runtime ok:", sys.version.split()[0])' \
    || die "bundled Python is missing required stdlib modules"

# Ship the standalone runtime inside the bundle: the launchers reference
# app/python relative to the unpacked directory.
log "[2b/7] installing the standalone Python into the bundle"
rm -rf "$STAGE/app/python"
cp -a "$CACHE/python/python" "$STAGE/app/python"
[[ -x "$STAGE/app/python/bin/python3" ]] || die "Python copy into the bundle failed"


log "[3/7] installing Playwright $PLAYWRIGHT_VERSION into the bundle"
"$PYBIN" -m pip install --no-cache-dir --quiet \
    --target "$STAGE/app/site-packages" "playwright==$PLAYWRIGHT_VERSION"
[[ -d "$STAGE/app/site-packages/playwright" ]] || die "playwright package not installed"

log "[4/7] downloading Chromium for the bundle (shipped at runtime)"
export PLAYWRIGHT_BROWSERS_PATH="$STAGE/browsers"
# The Playwright module lives in --target site-packages, which is not on
# sys.path by default; the launcher sets the same PYTHONPATH at runtime.
export PYTHONPATH="$STAGE/app/site-packages"
"$PYBIN" -m playwright install chromium
find "$STAGE/browsers" -maxdepth 1 -mindepth 1 -type d -print | sed 's/^/[bundle]   /'
find "$STAGE/browsers" -maxdepth 1 -type d -name 'chromium-*' | grep -q . \
    || die "Chromium was not installed into the bundle"

log "[5/7] collecting third-party license notices"
NOTICES="$STAGE/THIRD-PARTY-NOTICES"

# Bundled Chromium version, used to pin the matching license documents.
CHROME_BIN=$(find "$STAGE/browsers" -type f -path '*chrome-linux64/chrome' | head -1)
[[ -n "$CHROME_BIN" ]] || die "bundled chrome binary not found"
CHROMIUM_VERSION=$("$CHROME_BIN" --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+' | head -1)
[[ -n "$CHROMIUM_VERSION" ]] || die "cannot determine the bundled Chromium version"
log "bundled Chromium version: $CHROMIUM_VERSION"

# Top-level Chromium license (BSD-3-Clause) for the exact bundled version.
if curl -fsSL --retry 3 \
        "https://chromium.googlesource.com/chromium/src/+/refs/tags/$CHROMIUM_VERSION/LICENSE?format=TEXT" \
        | base64 -d > "$NOTICES/Chromium-LICENSE.txt" \
        && grep -q 'Chromium Authors' "$NOTICES/Chromium-LICENSE.txt"; then
    log "Chromium-LICENSE.txt fetched for $CHROMIUM_VERSION"
else
    cp "$ROOT/build/licenses/CHROMIUM-BSD-LICENSE.txt" "$NOTICES/Chromium-LICENSE.txt"
    log "warning: using the bundled fallback Chromium license text"
fi

# License files shipped inside the Playwright browser archives.
while IFS= read -r f; do
    name=$(basename "$(dirname "$f")")
    cp "$f" "$NOTICES/${name}-$(basename "$f")"
done < <(find "$STAGE/browsers" -type f -iname 'LICENSE*')

# Python runtime license (PSF) if shipped inside the standalone build.
while IFS= read -r f; do
    cp "$f" "$STAGE/THIRD-PARTY-NOTICES/Python-$(basename "$f")"
done < <(find "$CACHE/python" -iname 'LICENSE*' -type f | head -3)

# Index for every redistribution notice shipped in the bundle.
{
    echo '# Third-party notices'
    echo
    echo 'This bundle redistributes unmodified binaries of the following third-party software.'
    echo 'Review the listed documents before any redistribution.'
    echo
    echo '- World Ping TUI application code: MIT License (`../LICENSE.txt`)'
    echo '- Python 3.12 runtime: PSF License Version 2 (`Python-*` files in this directory)'
    echo '- Playwright and its Python dependencies: Apache License 2.0 and others'
    echo '  (see `python-packages/` in this directory for every shipped license file)'
    echo "- Chromium $CHROMIUM_VERSION (Playwright build, unmodified): BSD-3-Clause"
    echo '  (`Chromium-LICENSE.txt` is the top-level license). The complete third-party'
    echo '  license list for the bundled Chromium build is shipped verbatim in'
    echo '  `chrome-headless-shell-linux64-LICENSE.headless_shell` (all 763 bundled'
    echo '  projects) and is also available inside the browser at `chrome://credits`.'
    echo '  Source: https://chromium.googlesource.com/chromium/src/'
    echo '- chromium-headless-shell: see the Headless-shell license file in this directory'
} > "$NOTICES/README.md"

# License files shipped by every Python package (playwright, greenlet, pyee...).
while IFS= read -r d; do
    name=$(basename "$d")
    dest="$STAGE/THIRD-PARTY-NOTICES/python-packages/$name"
    mkdir -p "$dest"
    find "$d" -maxdepth 1 -type f \( -iname 'LICENSE*' -o -iname 'COPYING*' -o -iname 'NOTICE*' \) \
        -exec cp {} "$dest/" \; || true
done < <(find "$STAGE/app/site-packages" -maxdepth 2 -type d -name '*.dist-info')
log "license files bundled: $(find "$STAGE/THIRD-PARTY-NOTICES" -type f | wc -l)"

log "[6/7] installing launchers and documentation"
install -m 0755 "$ROOT/build/run-tui.sh" "$STAGE/run-tui.sh"
install -m 0755 "$ROOT/build/run-cli.sh" "$STAGE/run-cli.sh"
install -m 0755 "$ROOT/build/lib/doctor.sh" "$STAGE/lib/doctor.sh"
install -m 0644 "$ROOT/build/README-bin.md" "$STAGE/README-bin.md"
install -m 0644 "$ROOT/LICENSE" "$STAGE/LICENSE.txt"

log "[7/7] cleaning transient files and packing $BUNDLE_NAME-$VERSION-linux-x86_64.tar.gz"
# Bytecode caches are generated while Playwright runs during assembly.
find "$STAGE" -type d -name '__pycache__' -prune -exec rm -rf {} +
find "$STAGE" -type f -name '*.py[co]' -delete
TARBALL="$OUT_DIR/$BUNDLE_NAME-$VERSION-linux-x86_64.tar.gz"
tar -C "$OUT_DIR" --owner=0 --group=0 --numeric-owner -czf "$TARBALL" "$BUNDLE_NAME"
( cd "$OUT_DIR" && sha256sum "$(basename "$TARBALL")" > SHA256SUMS )

log "created: $TARBALL ($(du -h "$TARBALL" | cut -f1))"
log "sha256:  $(cat "$OUT_DIR/SHA256SUMS")"
