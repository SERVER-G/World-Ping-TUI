#!/usr/bin/env python3
"""Extract the embedded Python sources from the shell launchers.

Each world-ping-*.sh stores its Python program in a quoted heredoc
(``<<'PY'`` ... ``PY``).  This script copies that region into standalone
.py files that are used to assemble the portable offline bundle.  The
extracted files are syntax-checked with py_compile so a broken extraction
fails the build instead of shipping a bundle that cannot start.
"""
import argparse
import py_compile
from pathlib import Path

SOURCES = {
    'world-ping-tui.sh': 'world_ping_tui.py',
    'world-ping-test.sh': 'world_ping_test.py',
}


def extract(shell_path: Path) -> str:
    lines = shell_path.read_text(encoding='utf-8').splitlines()
    start = None
    for i, line in enumerate(lines):
        if "<<'PY'" in line:
            start = i + 1
            break
    if start is None:
        raise SystemExit(f'error: heredoc start not found in {shell_path}')
    end = None
    for i in range(start, len(lines)):
        if lines[i] == 'PY':
            end = i
            break
    if end is None:
        raise SystemExit(f'error: heredoc terminator PY not found in {shell_path}')
    return '\n'.join(lines[start:end]) + '\n'


def main() -> None:
    ap = argparse.ArgumentParser(description='Extract embedded Python sources from shell launchers')
    ap.add_argument('--out', required=True, help='output directory for the .py files')
    ap.add_argument('--root', default='.', help='repository root containing the shell launchers')
    args = ap.parse_args()
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    for src, dst in SOURCES.items():
        text = extract(Path(args.root) / src)
        target = out / dst
        target.write_text(text, encoding='utf-8')
        target.chmod(0o644)
        py_compile.compile(str(target), doraise=True, cfile=str(target.with_suffix('.pyc')))
        target.with_suffix('.pyc').unlink()
        print(f'extracted {src} -> {target} ({len(text.splitlines())} lines, syntax ok)')


if __name__ == '__main__':
    main()
