# nyaawn

[English](README.md)

![画面の下で、ドット絵の猫が動いている。白黒、茶トラ、グレーのトラ、白の4匹である。3匹が小さなノートパソコンのキーを打ち、4匹目が歩いてきてキーを打ち始める。1匹は「!」の吹き出しと「web-app」と書かれた札の下で鳴く。1匹は毛を逆立て、そのあと伸びをしてあくびをし、チェックの印の吹き出しと「api-server」と書かれた札の下に座る。1匹は毛玉を吐く。1匹は砂時計の吹き出しと「shop」と書かれた札の下で待つ。最後に1匹が歩いて帰る。](docs/demo.gif)

nyaawn は、Claude Code のセッションごとに、Mac の画面の下にドット絵の猫を1匹ずつ出すアプリである。
猫はそれぞれ、自分のセッションの様子に合わせて動く。

| セッション | 猫 |
|---|---|
| 始まる | 画面の右端から歩いてきて座る |
| 作業している | ノートパソコンのキーを打つ |
| 許可や答えを求めている | 「!」の吹き出しを出して鳴く。リポジトリの名前も出す |
| ツールの実行に失敗した | 毛を逆立てる |
| エラーで止まった（サーバーのエラーや、ログインが切れたときなど） | 毛を逆立て、そのあと「!」の吹き出しを出して鳴く |
| コンテキストをコンパクションした | 毛玉を吐く |
| 使用量のリミットで止まった | 砂時計の吹き出しの下で待つ。リポジトリの名前も出す |
| 応答を終えた | 伸びをしてあくびをし、チェックの印の吹き出しを出して座る。リポジトリの名前も出す |
| しばらく何も起きていない | 丸くなって眠る |
| 終わる | 右へ歩いて出ていく |

猫の毛色と部品（目・耳・しっぽ・首輪など）は作業ディレクトリから決まるので、同じリポジトリにはいつも同じ猫が来る。
毛色は24種類ある。
ポインタを猫に重ねると、リポジトリの名前が出る。
猫をクリックすると、そのセッションのターミナルへ移る。nyaawn は、セッションを表示しているアプリを前面に出す。
tmux や herdr を使っていればペインも選び、iTerm2 や Terminal ではタブも選ぶ。iTerm2 では、分割したタブの中のペインも選ぶ。タブを選ぶときは、nyaawn がターミナルのアプリを操作してよいかを、macOS が一度だけ尋ねる。

> [!NOTE]
> nyaawn は最初の版である。作者の Mac では本物の Claude Code のセッションで動いているが、ほかの環境ではまだ動かしていない。

## インストール

nyaawn は、macOS 13 以降の、Apple シリコンの Mac と Intel の Mac で動く。[Claude Code](https://code.claude.com/docs) のセッションを猫にする。

### Homebrew で入れる

```sh
brew install ma-chisuke/nyaawn/nyaawn
nyaawn install
```

### Homebrew を使わずに入れる

```sh
curl -fsSL https://raw.githubusercontent.com/ma-chisuke/nyaawn/main/scripts/install.sh | sh
```

このスクリプトは、最新のリリースをダウンロードし、ハッシュを確かめ、そこから `nyaawn install` を実行する。
スクリプトは、`nyaawn` を `PATH` に置かない。このページの `nyaawn` は、入れた写しのパス `~/Library/Application\ Support/nyaawn/bin/nyaawn` に読み替えて実行する。

入れるときは、この2つの方法のどちらかを使い、リリースをブラウザでダウンロードしない。実行ファイルは Apple の公証を受けておらず、macOS は、ブラウザがダウンロードしたそのようなファイルの実行を止める。

### `nyaawn install` がすること

- 実行ファイルを `~/Library/Application Support/nyaawn/bin/nyaawn` に写す。アプリと hook は、この写しを実行する。
- LaunchAgent を足す。LaunchAgent は、いますぐと、ログインのたびと、アプリが異常終了したあとに、アプリを起動する。macOS は「バックグラウンド項目が追加されました」という通知を1回出す。
- `~/.claude/settings.json` に hook を足して Claude Code とつなぐかどうかを尋ねる。[Claude Code とつなぐ](#claude-code-とつなぐ)を参照。

アプリは Dock にアイコンを出さない。猫は、Claude Code のセッションが始まったときか、次の出来事を送ったときに歩いてくる。
すぐに猫を見るには `nyaawn demo` を実行する。作り物のセッションで約1分、猫が出る。

### 更新する

```sh
brew upgrade nyaawn
nyaawn install  # アプリと hook が実行する写しを差し替える
```

Homebrew を使わないときは、スクリプトをもう一度実行する。

更新したあとは、次のログインのときに、macOS が「バックグラウンド項目が追加されました」という通知をもう1回出す。

### アンインストール

```sh
nyaawn uninstall  # アプリを止め、写しと LaunchAgent を消す。hook も外すかどうかを尋ねる
brew uninstall nyaawn
```

`nyaawn uninstall` は、フォルダ `~/Library/Application Support/nyaawn/` を残す。セッションの記録、クリックのログ、設定ファイルのバックアップが入っている。要らなければ消してよい。

### ソースからビルドする

Swift 5.9 以降が要る。Xcode のコマンドラインツールでよい。

```sh
swift build -c release
.build/release/nyaawn install  # ビルドを入れる
```

ビルドし直したら、もう一度 `install` を実行して新しいビルドを入れる。
入れずにビルドを試すには `.build/release/nyaawn` を実行し、Ctrl-C で止める。

## Claude Code とつなぐ

Claude Code は、設定ファイル（`~/.claude/settings.json`）の hook を通して、セッションの様子を nyaawn に知らせる。
`nyaawn install` は、hook を足すかどうかを尋ねる。自分で足したり外したりもできる。

```sh
nyaawn hooks add     # 設定ファイルに hook を足す。
nyaawn hooks remove  # 足した hook を外す。
nyaawn hooks         # 表示だけする。手で足すときに使う。
```

hook が入ると、すべてのセッションの出来事が猫に届く。
hook は入れた写しを実行するので、新しい版やビルドがあっても、もう一度 `nyaawn install` を実行するまで hook の動きは変わらない。

`hooks add` は、ファイルのほかの部分を変えない。キーの順番と書式はそのままで、hook はそれぞれの出来事の最後に足す。そのため、差分には足した行だけが出る。
`hooks remove` は、その hook だけを外す。ファイルは足す前の内容に戻る。
新しい nyaawn で出来事が1つ増えたときや hook の書き方が変わったときは、`hooks add` がその出来事の hook だけを足し、ほかの hook はその場でコマンドだけを書き換える。`install` も、そうするかどうかを尋ねる。
どちらもシンボリックリンクをたどり、変える前のファイルを `~/Library/Application Support/nyaawn/settings.backup.json` に残す。
JSON として読めないファイルには手を付けない。

- どの hook も `nyaawn hook` を実行する。入れた写しがなくなっているときは、何もしない。標準入力から出来事の JSON を読み、`~/Library/Application Support/nyaawn/sessions/` にセッションの記録を書き、何も出力しない。
- hook には `"async": true` を付けてあるので、Claude Code は hook の終わりを待たない。
- プロセスが強制終了されたときのように、終了の hook が来ないままセッションが終わったときは、そのセッションの Claude Code のプロセスがいなくなったことをアプリが見て、猫を帰す。

## 絵を確かめる

```sh
.build/release/nyaawn sheet out/sheet.png        # すべての毛色・部品・姿勢
.build/release/nyaawn snapshot out/snapshot.png  # 画面の下の帯
.build/release/nyaawn film out/film.png          # すべての状態を通る1匹の猫のコマ送り
```

猫の絵は `Sources/nyaawn/Sprites.swift` に、1文字を1ドットとする文字の並びのデータとして入っている。

## まだできていないこと

残っている作業は [issue](https://github.com/ma-chisuke/nyaawn/issues) にある。主なものは次のとおりである。

- iTerm2 と Terminal 以外のターミナルで、窓やタブを選ぶこと（いまのクリックは、アプリを前面に出すだけ）
- メイン以外のディスプレイ
- 操作スペースを切り替えるあいだも猫をその場に出しておくこと（いまは一瞬消える）

## ライセンス

[MIT](LICENSE)

<!-- i18n-source: README.md sha256:f2645c502500612800b44868acb48c0855bbbda30c7d0bd89d15834fafd5414e -->
