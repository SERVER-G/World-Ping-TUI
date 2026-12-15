# World Ping TUI — ポータブル版 (Linux x86_64)

この tarball は、Meter.net の [World Ping Test](https://www.meter.net/tools/world-ping-test/) を
ターミナルから実行する TUI の完全オフライン動作版です。Python のインストール、
仮想環境の作成、パッケージのダウンロードは不要です。展開して実行するだけです。

## 同梱物

- `app/python/` — Python 3.12 ランタイム(python-build-standalone ビルド)
- `app/site-packages/` — Playwright とその依存ライブラリ
- `browsers/` — Playwright 版 Chromium(本体と headless shell)
- `run-tui.sh` — TUI 起動ランチャー
- `run-cli.sh` — 非対話型 CLI 起動ランチャー
- `lib/doctor.sh` — 動作環境の診断スクリプト
- `THIRD-PARTY-NOTICES/` — 同梱ソフトウェアのライセンス表記

## 使い方

```bash
tar xzf world-ping-tui-*.tar.gz
cd world-ping-tui
./run-tui.sh                  # TUI を起動
./run-tui.sh --interval 60    # 測定終了後 60 秒待って自動再測定
./run-cli.sh --format csv > results.csv   # 非対話で CSV 保存
```

起動後は `Tab` で表示切替、`o` でソート、`r` で再測定、`x` で停止、
`s` で CSV 保存、`q` で終了します。

## 動作要件

- Linux x86_64、glibc 2.17 以上(CentOS 7 / Ubuntu 14.04 以降相当)
- curses 互換端末(xterm 系など)
- Chromium が動作するための共有ライブラリ(libnss3、libgbm など)。
  最小構成のディストリビューションでは不足することがあります。

ライブラリ不足の診断は:

```bash
./run-tui.sh --doctor
```

不足が表示された場合の導入例:

```bash
# Debian / Ubuntu
sudo apt install libnss3 libnspr4 libatk1.0-0 libatk-bridge2.0-0 libcups2 \
  libdrm2 libxkbcommon0 libxcomposite1 libxdamage1 libxfixes3 libxrandr2 \
  libgbm1 libasound2
# Fedora
sudo dnf install nss nspr atk at-spi2-atk cups-libs libdrm libxkbcommon \
  libXcomposite libXdamage libXfixes libXrandr mesa-libgbm alsa-lib
# Arch
sudo pacman -S nss nspr atk libcups libdrm libxkbcommon libxcomposite \
  libxdamage libxfixes libxrandr
```

## オフライン検証(測定を行わないテスト)

```bash
./run-tui.sh --self-test      # パーサと RTT 色分けの検査
./run-cli.sh --self-test      # CLI のオフライン検査
./run-tui.sh --demo-html demo.html   # 保存したページのオフライン再生
```

## 注意

- 「オフライン版」はセットアップにネットワークを必要としないという意味です。
  測定自体は Meter.net への通信を行います。公共の測定設備のため、必要な頻度でのみご使用ください。
- 測定値は ICMP ping ではなく、公式ページと同じ WebSocket メッセージの往復時間です。
- 本パッケージは Meter.net の公式製品ではありません。
- ライセンス: `LICENSE.txt`(MIT)。同梱ソフトウェアのライセンスは
  `THIRD-PARTY-NOTICES/` に収録しています。
- Chromium は改変せずに同梱しています。Chromium に含まれる全サードパーティ
  ライブラリのライセンス一覧は、同梱ブラウザ自身の `chrome://credits` で確認
  できます。上位ライセンス(BSD-3-Clause)は `THIRD-PARTY-NOTICES/Chromium-LICENSE.txt`、
  同梱バージョンなどの詳細は `THIRD-PARTY-NOTICES/README.md` を参照してください。
  Chromium のソースコードは https://chromium.googlesource.com/chromium/src/ で公開されています。

---

English summary: unpack the tarball and run `./run-tui.sh`. The bundle contains
Python 3.12, Playwright and Chromium, so no installation and no network access
are needed for setup. Requirements: Linux x86_64 with glibc 2.17+ and the shared
libraries Chromium needs (run `./run-tui.sh --doctor` on minimal distributions).
