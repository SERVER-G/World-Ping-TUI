## Portable offline bundle (Linux x86_64)

展開するだけで実行できる完全オフライン版です。Python・仮想環境・ネットワーク接続なしで TUI を起動できます。

```bash
tar xzf world-ping-tui-*.tar.gz
cd world-ping-tui
./run-tui.sh
```

- 同梱: Python 3.12(python-build-standalone)、Playwright、Chromium(本体 + headless shell)
- 動作要件: Linux x86_64、glibc 2.17 以上。最小構成ディストリビューションでは `./run-tui.sh --doctor` で不足ライブラリを診断できます。
- ソースから実行する場合の従来の手順は README を参照してください。

### 同梱ライブラリのライセンス

- Chromium: BSD-3-Clause(`THIRD-PARTY-NOTICES/Chromium-LICENSE.txt`)。全サードパーティ表記は同梱ブラウザの `chrome://credits` に内蔵
- Playwright: Apache-2.0
- Python ランタイム: PSF License
- World Ping TUI 本体: MIT(`LICENSE.txt`)
