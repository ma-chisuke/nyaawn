# nyaawn

[English](README.md)

![画面の下に、ドット絵の猫が5匹並んでいる。2匹は小さなノートパソコンのキーを打ち、1匹はチェックの印の吹き出しと「docs」と書かれた札の下に座り、1匹は「!」の吹き出しと「web-app」と書かれた札の下で鳴き、1匹には「infra」と書かれた札が出ている。](docs/snapshot.png)

nyaawn は、Claude Code のセッションごとに、Mac の画面の下にドット絵の猫を1匹ずつ出すアプリである。
猫はそれぞれ、自分のセッションの様子に合わせて動く。

名前は「ニャーン」と読む。猫の「にゃー」と、英語の yawn（あくび）を合わせた。
セッションが仕事を終えると、その猫は伸びをしてあくびをし、チェックの印を出してユーザーを待つ。

| セッション | 猫 |
|---|---|
| 始まる | 画面の右端から歩いてきて座る |
| 作業している | ノートパソコンのキーを打つ |
| 許可や答えを求めている | 「!」の吹き出しを出して鳴く。リポジトリの名前も出す |
| ツールの実行に失敗した | 毛を逆立てる |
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

## 入れる

nyaawn は、macOS 13 以降の、Apple シリコンの Mac と Intel の Mac で動く。

[Homebrew](https://brew.sh) で入れる。

```sh
brew install ma-chisuke/nyaawn/nyaawn
nyaawn install  # アプリを起動し、ログインのたびに起動するようにする。Claude Code とつなぐかも尋ねる
nyaawn demo     # 作り物のセッションで約1分、猫を出す
```

Homebrew を使わないときは、次のスクリプトが最新のリリースをダウンロードし、そこから `nyaawn install` を実行する。

```sh
curl -fsSL https://raw.githubusercontent.com/ma-chisuke/nyaawn/main/scripts/install.sh | sh
```

アプリは Dock にアイコンを出さない。
`nyaawn install` は、実行ファイルを `~/Library/Application Support/nyaawn/bin/nyaawn` に写し、LaunchAgent を足す。LaunchAgent は、ログインのたびと、アプリが異常終了したあとに、アプリを起動する。
アプリと hook は、この写しを実行する。そのため、`brew upgrade nyaawn` のあとには、もう一度 `nyaawn install` を実行する。Homebrew を使わないときは、スクリプトをもう一度実行すると新しい版になる。
`nyaawn uninstall` は、アプリを止めて、この2つを消す。hook も外すかどうかを尋ねる。`brew uninstall nyaawn` の前に実行する。

スクリプトは、`nyaawn` を `PATH` に置かない。このページの `nyaawn` は、写しのパス `~/Library/Application\ Support/nyaawn/bin/nyaawn` に読み替えて実行する。

入れるときは、この2つの方法のどちらかを使い、リリースをブラウザでダウンロードしない。実行ファイルは Apple の公証を受けておらず、macOS は、ブラウザがダウンロードしたそのようなファイルの実行を止める。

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

<!-- i18n-source: README.md sha256:9ddd32cc6c7f489b9e8a0df9da8d1a3d6300d1e9122742e928bb09ad949de025 -->
