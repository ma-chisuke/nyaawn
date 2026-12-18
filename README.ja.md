# nyaawn

[English](README.md)

![画面の下に、ドット絵の猫が5匹並んでいる。1匹は毛づくろいをし、1匹は眠り、1匹は「!」の吹き出しと「web-app」と書かれた札の下で鳴いている。](docs/snapshot.png)

nyaawn は、Claude Code のセッションごとに、Mac の画面の下にドット絵の猫を1匹ずつ出すアプリである。
猫はそれぞれ、自分のセッションの様子に合わせて動く。

名前は「ニャーン」と読む。猫の「にゃー」と、英語の yawn（あくび）を合わせた。
セッションが仕事を終えると、その猫は伸びをしてあくびをし、眠ってしまう。

| セッション | 猫 |
|---|---|
| 始まる | 画面の右端から歩いてきて座る |
| 作業している | まばたきする、毛づくろいする、近くを少しうろうろする |
| 許可や答えを求めている | 「!」の吹き出しを出して鳴く。リポジトリの名前も出す |
| ツールの実行に失敗した | 毛を逆立てる |
| 応答を終えた | 伸びをしてあくびをし、丸くなって眠る |
| 終わる | 右へ歩いて出ていく |

猫の毛色と部品（目・耳・しっぽ・首輪など）は作業ディレクトリから決まるので、同じリポジトリにはいつも同じ猫が来る。
毛色は24種類ある。

> [!NOTE]
> nyaawn は最初の版である。作り物のセッションでは動かしたが、本物の Claude Code のセッションではまだ動かしていない。

## 動かす

Swift 5.9 以降（Xcode のコマンドラインツールでよい）と macOS 13 以降が要る。

```sh
swift build -c release
.build/release/nyaawn          # アプリを起動する。Dock にアイコンは出ない
.build/release/nyaawn demo     # 別のターミナルで：作り物のセッションで約1分、猫を出す
```

アプリを止めるには、起動したターミナルで Ctrl-C を押すか、`pkill -x nyaawn` を実行する。

## Claude Code とつなぐ

`nyaawn hooks` は、Claude Code の設定（`~/.claude/settings.json`）に足す hook を表示する。
これを設定に足すと、すべてのセッションの出来事が猫に届く。

```sh
.build/release/nyaawn hooks
```

- どの hook も `nyaawn hook` を実行する。標準入力から出来事の JSON を読み、`~/Library/Application Support/nyaawn/sessions/` にセッションの記録を書き、何も出力しない。
- hook には `"async": true` を付けてあるので、Claude Code は hook の終わりを待たない。
- ターミナルを閉じたときのように、終了の hook が来ないままセッションが終わったときは、そのセッションの Claude Code のプロセスがいなくなったことをアプリが見て、猫を帰す。

## 絵を確かめる

```sh
.build/release/nyaawn sheet out/sheet.png        # すべての毛色・部品・姿勢
.build/release/nyaawn snapshot out/snapshot.png  # 画面の下の帯
```

猫の絵は `Sources/nyaawn/Sprites.swift` に、1文字を1ドットとする文字の並びのデータとして入っている。

## まだできていないこと

- 猫をクリックして、そのセッションのターミナルに戻る
- メイン以外のディスプレイ
- ログイン時に起動するアプリのバンドル
- 設定ファイルへの hook の書き込み（いまは表示するだけ）

## ライセンス

[MIT](LICENSE)

<!-- i18n-source: README.md sha256:107b9ae545942702905d03c604d28a9f2e55047060b062bbf4682cd706b23baf -->
