#!/usr/bin/env bash
# Bundle doctor: verify that the bundled Chromium can run on this machine.
set -uo pipefail
DIR="${1:?usage: doctor.sh <bundle-dir>}"

echo "World Ping TUI bundle diagnostics"
echo "  bundle: $DIR"
echo "  kernel: $(uname -srm)"
if command -v ldd >/dev/null 2>&1; then
    echo "  libc:   $(ldd --version 2>/dev/null | head -1)"
else
    echo "  libc:   ldd not available"
fi
echo

targets=()
while IFS= read -r -d '' exe; do targets+=("$exe"); done < <(
    find "$DIR/browsers" -type f \( -name chrome -o -name headless_shell \) -perm -u+x -print0 2>/dev/null
)

if [[ ${#targets[@]} -eq 0 ]]; then
    echo "MISSING: no Chromium executables found under $DIR/browsers"
    exit 1
fi

ok=1
for exe in "${targets[@]}"; do
    name=$(basename "$exe")
    missing=$(ldd "$exe" 2>/dev/null | awk '/not found/{print $1}' | sort -u)
    if [[ -z "$missing" ]]; then
        echo "OK:      $name - all shared libraries resolved"
    else
        ok=0
        echo "MISSING: $name cannot resolve:"
        for lib in $missing; do echo "         $lib"; done
    fi
done

if [[ $ok -eq 1 ]]; then
    echo
    echo "All Chromium libraries resolved. Start the TUI with: ./run-tui.sh"
else
    echo
    echo "Install the missing packages, for example:"
    echo "  Debian/Ubuntu: sudo apt install libnss3 libnspr4 libatk1.0-0 libatk-bridge2.0-0 libcups2 libdrm2 libxkbcommon0 libxcomposite1 libxdamage1 libxfixes3 libxrandr2 libgbm1 libasound2"
    echo "  Fedora:        sudo dnf install nss nspr atk at-spi2-atk cups-libs libdrm libxkbcommon libXcomposite libXdamage libXfixes libXrandr mesa-libgbm alsa-lib"
    echo "  Arch:          sudo pacman -S nss nspr atk libcups libdrm libxkbcommon libxcomposite libxdamage libxfixes libxrandr"
fi
exit $((1 - ok))
