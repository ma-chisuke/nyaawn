# セキュリティ

[English](SECURITY.md)

## 脆弱性を報告する

脆弱性は非公開で報告してほしい。issue は公開されるので、issue には書かないでほしい。

報告には[非公開の報告のフォーム](https://github.com/ma-chisuke/nyaawn/security/advisories/new)を使う。リポジトリの Security タブの「Report a vulnerability」からも同じフォームが開く。送った内容を見られるのはメンテナーだけである。

報告には次のことを書いてほしい。

- バージョン（`nyaawn --version`）と、入れた方法（Homebrew、インストールのスクリプト、ソースからのビルドのどれか）
- 攻撃者にできることと、そのために攻撃者に必要なもの
- それを再現する手順

nyaawn は1人が空いた時間でメンテナンスしているので、返事には数日かかることがある。修正は新しいリリースとして出す。そのあと、報告をセキュリティアドバイザリとして公開する。希望があれば、報告した人の名前を載せる。

Homebrew の tap（`ma-chisuke/homebrew-nyaawn`）にも同じフォームがある。formula についての報告は、どちらに送ってもよい。

## 修正の対象になるバージョン

修正を出すのは、最新のリリースだけである。

## nyaawn が触れるもの

不具合が何につながりうるかを判断する材料として、nyaawn が触れるものを挙げる。

- Claude Code は、hook の出来事が起きると `nyaawn hook` を実行する。hook は、標準入力から出来事を読み、`~/Library/Application Support/nyaawn/sessions/` にセッションごとのファイルを1つ書く。ファイルに入るのは、セッションの ID、作業ディレクトリ、状態、最後の出来事の名前、いくつかの時刻、プロセス ID である。プロンプトも応答も入らない。
- アプリは、それらのファイルを読んで猫を描く。ネットワークは使わない。
- 猫をクリックすると、アプリは `tmux`、`herdr`、`osascript` のどれかを実行して、そのセッションのターミナルを前面に出す。
- `nyaawn install` は、実行ファイルを `~/Library/Application Support/nyaawn/bin/` に写し、ログインのたびにそれを起動する LaunchAgent を足す。`~/.claude/settings.json` を変えるのは、ユーザーが了承したときと、`--hooks` を渡したときだけである。
- `scripts/install.sh` は、最新のリリースを GitHub からダウンロードし、SHA-256 のハッシュを確かめ、そこから `nyaawn install` を実行する。

<!-- i18n-source: SECURITY.md sha256:dd2bc1412a0c7bcd06790567bc1a6180bdba803d1ca4f846267c574b52c1b37d -->
