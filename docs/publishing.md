# GitHub 公開手順

[README に戻る](../README.md)

リポジトリ名の候補：`world-ping-tui`。

公開前に、Meter.net の利用条件・第三者サービスとの関係、README の説明、ライセンスを確認すること。プロジェクトのライセンスは作成者が決定する（未指定のため同梱していない）。公開リポジトリであるだけでは、第三者への改変・再配布の許諾を意味しない。

## GitHub Web UI から作成する場合

GitHub で空のリポジトリを作成する。README・.gitignore・LICENSE の自動生成は選択せず、必要に応じて後から LICENSE を追加する。

```bash
unzip world-ping-tui-github.zip
cd world-ping-tui
chmod +x world-ping-tui.sh world-ping-test.sh tests/smoke.sh
git init -b main
git add .
git status --short
git diff --cached --stat
git commit -m "Initial release of World Ping TUI"
git remote add origin https://github.com/YOUR_ACCOUNT/world-ping-tui.git
git push -u origin main
```

`YOUR_ACCOUNT` を自分のユーザー名または組織名に置き換える。GitHub に対する認証と Git の user.name / user.email 設定は自分の環境で済ませる。

## GitHub CLI を使う場合

認証済みの `gh` があり、公開する意思とライセンス条件を確認した場合のみ実行する。

```bash
gh repo create world-ping-tui --public --source=. --remote=origin --push
```

上のコマンドはローカルコミット作成後に、Web UI でのリポジトリ作成・remote 追加・push の代わりに使う。非公開にする場合は `--private`。

GitHub の About 欄の候補：

> A btop-style Linux TUI for Meter.net World Ping Test with live RTT, automatic re-scans and CSV export.

Topics 候補: `tui`, `networking`, `latency`, `websocket`, `linux`, `playwright`, `curses`。

## ポータブル版のビルドと公開

リリースには Linux x86_64 向けの完全オフライン tarball(Python 3.12 + Playwright + Chromium 同梱)を添付する。

```bash
VERSION=v3.1.0 bash build/package.sh build/dist   # ビルド(数分、ネットワーク必要)
WITH_TTY=1 bash build/test-package.sh build/dist/world-ping-tui tests/fixtures  # オフライン検証
git tag v3.1.0 && git push origin v3.1.0          # タグ push で CI がビルド・検証・公開
```

`v*` タグの push で GitHub Actions がビルド、オフライン検証、リリース公開まで行う(`.github/workflows/release.yml`)。手元でビルドした成果物をそのまま添付することもできる。同梱ライブラリのライセンス表記は `THIRD-PARTY-NOTICES/` に自動で収集されるため、成果物から削除しないこと。
