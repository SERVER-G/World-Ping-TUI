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
