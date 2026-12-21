# AGENTS.md

コーディングエージェント向けの指示である。人は [README.ja.md](README.ja.md) から読む。

nyaawn は、Claude Code のセッションごとに、画面の下にドット絵の猫を1匹ずつ出す Mac のアプリである。
これまでに決まったこととその理由、アプリの仕組み、確かめたことは [docs/design.ja.md](docs/design.ja.md) にある。
残っている作業は [GitHub の issue](https://github.com/ma-chisuke/nyaawn/issues) にある。
作業を始める前に読む。

## コマンド

| コマンド | 使いどころ |
|---|---|
| `swift build -c release` | `.build/release/nyaawn` をビルドする。初回は約3分、2回目からは数秒かかる。 |
| `swift test` | テストを実行する。Swift 6 のツールチェーンが必要で、Xcode は要らない。 |
| `.build/release/nyaawn install` | ビルドを `~/Library/Application Support/nyaawn/bin/nyaawn` に写して起動し、ログインのたびに起動するようにする。`uninstall` で元に戻す。どちらも、ターミナルから実行したときは、設定ファイルの hook を変える前に尋ねる。ターミナルがないときは、`--hooks` を付けないかぎり、設定ファイルに触らない。 |
| `.build/release/nyaawn` | 入れずに、ビルドからアプリを起動する。Dock にアイコンは出ない。Ctrl-C で止める。入れたアプリが動いているあいだは、すぐに終了する。 |
| `.build/release/nyaawn watch` | セッションごとに、記録の状態と猫が表示する状態を、変わるたびに表示する。Ctrl-C で止める。 |
| `.build/release/nyaawn demo` | 作り物のセッションで、約70秒、猫を出す。先にアプリを起動しておく。 |
| `.build/release/nyaawn focus <session_id>` | 猫のクリックと同じように、セッションのターミナルへ移る。`--here` を付けると、このプロセスで行い、手順を1つずつ表示する。 |
| `.build/release/nyaawn sheet out/sheet.png` | すべての毛色・部品・姿勢を1枚の画像に描く。 |
| `.build/release/nyaawn snapshot out/snapshot.png` | 作り物の5つのセッションで、画面の下の帯を描く。 |
| `.build/release/nyaawn film out/film.png` | セッションがすべての状態を通るあいだの1匹の猫を、コマ送りで描く。 |
| `.build/release/nyaawn gif out/demo.gif` | 作り物の4つのセッションで、帯の動きを GIF に描く。README の先頭の画像 `docs/demo.gif` は、これで作る。 |
| `.build/release/nyaawn hooks` | Claude Code とつなぐための hook を表示する。`hooks add <file>` は設定ファイルに hook を書き込み、`hooks remove <file>` は外す。ファイルを指定しないと、どちらも `~/.claude/settings.json` を変える。 |
| `.build/release/nyaawn --version` | バージョンを表示する。 |
| `scripts/i18n.sh` | 日本語の対訳が、英語の原文に追いついているかを確かめる。 |
| `scripts/release.sh` | リリースに置くファイルを `out/release` に作る。Apple シリコンと Intel の両方で動く実行ファイル、そのハッシュ、Homebrew の formula である。アップロードはしない。 |

テストは、画面が要らないコードを確かめる。ディレクトリが受け取る猫、hook の出来事から状態への対応、hook が書く記録、ほかの Stop hook を待つ処理、設定ファイルの変更、コンパクションのあとに猫がとる姿勢の順番がその対象である。
コードを変えたら、コミットの前にテストを実行する。テストで確かめられる変更には、テストを足す。
絵、動き、ウィンドウ、猫のクリックは、テストの対象ではない。これらは、下のルールに従って確かめる。
hook を手で試すときは、出来事を hook に流し込み、記録を読む。

```sh
echo '{"session_id":"test-1","cwd":"/tmp/x","hook_event_name":"UserPromptSubmit"}' | .build/release/nyaawn hook
cat ~/Library/Application\ Support/nyaawn/sessions/test-1.json
echo '{"session_id":"test-1","hook_event_name":"SessionEnd"}' | .build/release/nyaawn hook
```

## 置き場所

| パス | 中身 |
|---|---|
| `Sources/nyaawn/Sprites.swift` | 猫の毛色・部品・姿勢と、その塗り方。 |
| `Sources/nyaawn/Stage.swift` | 猫それぞれが、コマごとに何をするか。 |
| `Sources/nyaawn/Sessions.swift` | hook、セッションの記録、hook の出来事から状態への対応。 |
| `Sources/nyaawn/App.swift` | 窓と、コマを進めるタイマー。 |
| `Sources/nyaawn/Focus.swift` | 猫のクリックで行うこと。セッションのターミナルへ移る手順。 |
| `Sources/nyaawn/Settings.swift` | `hooks add` と `hooks remove`。Claude Code の設定ファイルを、テキストのまま変える。 |
| `Sources/nyaawn/Install.swift` | `install` と `uninstall`。入れた写しとログイン項目を扱う。 |
| `Sources/nyaawn/Tools.swift` | `sheet`・`snapshot`・`film`・`gif`・`demo`。 |
| `Sources/nyaawn/Version.swift` | ビルドのバージョン。 |
| `Tests/nyaawnTests/` | テスト。 |
| `docs/` | 設計のメモと、README に載せる画像。 |
| `scripts/` | このリポジトリのチェック、リリースのビルド、`install.sh`。`install.sh` は、ユーザーが Homebrew なしで入れるときに実行する。 |
| `.github/workflows/` | プルリクエストのたびにテストを実行するワークフローと、リリースをビルドするワークフロー。 |
| `.github/dependabot.yml` | ワークフローの Action に新しいバージョンが出たとき、Dependabot にプルリクエストを出させる設定。 |
| `SECURITY.md` | 脆弱性の報告の方法と、アプリが触れるもの。アプリが触れるものが変わったら、ここも変える。 |
| `out/` | 作業中に描いた画像。Git は無視する。 |

## 決まり

- **ユーザーより先に、自分で絵を見る。** 絵を変えたら `sheet` と `snapshot` を描き、画像を自分で見る。画面に出す大きさ（1ドット＝3pt）でも見る。動きを変えたら `film` も描く。その変更が README の GIF に出るときは、`gif` も描いてコマを見てから、`docs/demo.gif` に写す。そのあとで `open out/sheet.png` でユーザーに開く。
- **ディレクトリごとの猫を変えない。** `lookFor` は、作業ディレクトリのハッシュから毛色と部品を選ぶ。`allCoats` や選ぶ順番を変えると、すべての利用者の猫が別の猫になる。そうなる変更をしたときは、リリースノートに書く。ディレクトリの猫が変わると、`LooksTests.swift` のテストが失敗する。テストが期待する値は、リリースノートへの記載と同時にだけ変える。
- **1つの環境ではなく、どの環境でも動くように作る。** セッションを動かすターミナル・マルチプレクサ・エディタは、人によって違う。まず、そのどれでも動く部分を作る。特定の環境だけに要るものは、ほかの環境ではなくても済む小さな部品として足す。どの環境で試し、どの環境で試していないかを書く。
- **セッションを遅くしない。** Claude Code は、ツールを呼ぶたびに hook を実行する。hook は標準入力を読んでファイルを1つ書くだけにとどめ、`"async": true` で登録し、何も出力しない。いまは1回あたり約7ms かかる。
- **確かめたビルドだけを入れる。** すべてのセッションの hook と、画面に出ているアプリは、ビルドではなく入れた写しを実行する。`install` はこの両方を一度に置き換え、猫は歩いて入り直す。
- **`~/.claude/settings.json` を変える前に、ユーザーに聞く。** このファイルには、このリポジトリだけでなく、すべてのセッションの設定が入っている。`hooks add`・`hooks remove`・`install --hooks` を試すときは、ファイルの写しを指定するか、`CLAUDE_CONFIG_DIR` をスクラッチのフォルダに向ける。
- **ユーザーの設定ファイルは、テキストのまま変える。** このファイルをバージョン管理している人がいる。`Settings.swift` は、位置を突き止めた場所でだけテキストを足したり消したりする。そのため、キーの順番もファイルの書式も変わらず、`hooks remove` のあとのファイルは足す前と同じになる。ファイルを辞書に読み込んで書き戻す方法は使わない。
- **残っている作業は GitHub の issue にする。** 作業、わかっている不具合、決めていないこと、まだ確かめていないことは、文書の中の一覧に足さず、issue にする。issue は英語で書く。issue について調べたこと、試したこと、決めたことは、`docs/design.md` ではなく、その issue のコメントに書く。片がついたら issue を閉じる。`docs/design.md` を変えるのは、アプリの仕組みが変わったときである。
- **ワークフローの Action は、コミットの完全な SHA で指定する。** バージョンは、`actions/checkout@<sha> # v7.0.1` のように、そのあとのコメントに書く。Action をタグやブランチで指定したワークフローは、このリポジトリでは実行されない。
- 既存の作品やキャラクター（Nyan Cat など）に似せた絵や名前にしない。
- このリポジトリは公開している。issue とそのコメントも公開されている。そのどれにも、公開してはいけないものを入れない。実名、GitHub の noreply 以外のメールアドレス、自分のマシンのパスやファイル、そのマシンにあるほかのプロジェクトの名前や中身がそれにあたる。

## 言語

- コード、コメント、アプリが表示したり描いたりする文字、コミットメッセージ、issue は英語で書く。
- 文書 `foo.md` は英語で、これが原文である。日本語の対訳 `foo.ja.md` を同じ場所に置く。両方を同じコミットで変え、英語を先に書く。日本語が追いついたら `scripts/i18n.sh stamp` を実行する。対訳の最後の行に、英語のファイルのハッシュが記録される。
- 日本語はである調で書き、です・ます調にしない。`.claude/skills/japanese-tech-writing/SKILL.md` に従う。識別子・コマンド・パスはそのまま残す。用語は下の表に合わせ、新しい用語は使う前に表に足す。
- `CLAUDE.md` はこのファイルを読み込むだけで、`.claude/` の下のファイルは道具への指示である。どちらにも対訳はない。
- ユーザーとは日本語で話す。

| 英語 | 日本語 |
|---|---|
| session | セッション |
| coat | 毛色 |
| part (of a cat: eyes, ears, collar, and so on) | 部品 |
| pose | 姿勢 |
| sprite sheet (`sheet`) | 絵の一覧 |
| film (`film`) | コマ送りの絵 |
| laptop | ノートパソコン |
| bubble, check mark | 吹き出し、チェックの印 |
| hairball | 毛玉 |
| compaction, to compact the context | コンパクション、コンテキストをコンパクションする |
| strip (at the bottom of the screen) | 帯 |
| hook, hook event | hook、hook の出来事 |
| record (of a session) | 記録 |
| idle, working, waiting, done, limited (states of a session) | 待機中、作業中、呼んでいる、終わった、リミット待ち |
| usage limit, rate limit | 使用量のリミット、レート制限 |
| hourglass | 砂時計 |
| transcript (of a session) | トランスクリプト |
| made-up session | 作り物のセッション |
| installed copy | 入れた写し |
| install, upgrade, uninstall | インストール（文中の動詞は「入れる」）、更新、アンインストール |
| login item, launch agent | ログイン項目、LaunchAgent |
| permission prompt | 許可の確認 |
| permission mode | 許可のモード |
| terminal multiplexer, pane, tab | ターミナルマルチプレクサ、ペイン、タブ |
| server, client (of a multiplexer) | サーバー、クライアント |
| terminal device | 端末デバイス |
| socket | ソケット |
| subagent, background task | サブエージェント、バックグラウンドのタスク |
| issue (on GitHub) | issue |
| release, release notes, draft (of a release) | リリース、リリースノート、下書き |
| tap, formula (of Homebrew) | tap、formula |
| ad-hoc signature, notarization | アドホック署名、公証 |
| quarantine attribute | 検疫の属性 |
| app bundle | アプリバンドル |
| workflow (of GitHub Actions) | ワークフロー |
| pull request | プルリクエスト |
| squash (of a merge) | スカッシュ |
| action (of GitHub Actions) | Action |
| vulnerability, private report, security advisory | 脆弱性、非公開の報告、セキュリティアドバイザリ |
| maintainer | メンテナー |
| translation (of a document) | 対訳 |
| source (of a translation) | 原文 |

## コミットと push

- コミットメッセージは、命令形の件名と、理由を書いた本文にする。
- コミットの作成者は ma-chisuke で、メールアドレスは GitHub の noreply のものにする。このクローンのローカルの Git の設定で、どちらも設定してある。
- push は、ユーザーの了承を得てからにする。
- `main` に変更を入れられるのはプルリクエストだけで、そのチェック `test` が通ったあとに限る。作業はブランチで行う。`main` への push と force push、リリースのタグの付け替えは、誰にもできない。
- GitHub は、プルリクエストを1つのコミットにまとめてマージする（スカッシュ）。そのコミットの件名はプルリクエストのタイトルに、本文は各コミットのメッセージになる。タイトルは、コミットの件名と同じ書き方で書く。

## リリース

- バージョンは `Sources/nyaawn/Version.swift` にある。リリースは、そのバージョンにしたコミットに付けるタグ `v<version>` である。
- タグを push すると、`.github/workflows/release.yml` のワークフローが動く。ワークフローは、テストを実行し、`scripts/release.sh` でファイルを作り、リリースの下書きを作る。タグも push なので、ユーザーの了承を得てから push する。
- 下書きを公開するのはユーザーである。リリースノートは、アプリを使う人に向けて書く。ディレクトリの猫が変わるときは、そこに書く。
- 公開したリリースは変えられない。GitHub が、そのタグとファイルを固定する。ユーザーが下書きを公開する前に、下書きから `nyaawn.rb` とアーカイブをダウンロードして確かめる。あとで見つかった不具合は、新しいバージョンで直す。
- そのあと、リリースの `nyaawn.rb` を、tap（`ma-chisuke/homebrew-nyaawn`）の `Formula/nyaawn.rb` に写す。
- formula と `scripts/install.sh` がダウンロードできるのは、公開リポジトリの、公開したリリースだけである。その前に試すには、`scripts/release.sh` が作ったファイルを渡す。スクリプトには、`NYAAWN_RELEASE_URL` に `out/release` の `file://` の URL を設定する。formula は、`url` をそのような URL にして、`brew tap-new` で作った tap に置き、試したあとで tap を消す。

<!-- i18n-source: AGENTS.md sha256:d2abb188051c82498e0c593282dadcf4677638373ebaccc83960feb34da62b1e -->
