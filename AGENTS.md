# AGENTS.md

Instructions for coding agents. People start with [README.md](README.md).

nyaawn is a Mac app that puts a pixel-art cat at the bottom of the screen for each Claude Code session.
[docs/design.md](docs/design.md) holds the decisions so far and their reasons, how the app works, and what has been verified.
The open work is in the [issues on GitHub](https://github.com/ma-chisuke/nyaawn/issues).
Read it before you start.

## Commands

| Command | Use |
|---|---|
| `swift build -c release` | Build `.build/release/nyaawn`. The first build takes about 3 minutes, later ones a few seconds. |
| `swift test` | Run the tests. They need the Swift 6 toolchain, and no Xcode. |
| `.build/release/nyaawn install` | Copy the build to `~/Library/Application Support/nyaawn/bin/nyaawn`, start it, and start it at each login. `uninstall` undoes it. On a terminal, both ask before they change the hooks in the settings file. Without a terminal, they leave the file alone, unless you pass `--hooks`. |
| `.build/release/nyaawn` | Start the app from the build, without installing it. It has no Dock icon. Stop it with Ctrl-C. It exits at once while the installed app runs. |
| `.build/release/nyaawn watch` | Print each session's state as it changes: the one in its record, and the one that its cat shows. Stop it with Ctrl-C. |
| `.build/release/nyaawn demo` | Show cats for made-up sessions for about 70 seconds. Start the app first. |
| `.build/release/nyaawn focus <session_id>` | Go to the terminal of a session, as a click on its cat does. With `--here`, do it in this process and print each step. |
| `.build/release/nyaawn sheet out/sheet.png` | Draw every coat, part, and pose into one image. |
| `.build/release/nyaawn snapshot out/snapshot.png` | Draw the strip at the bottom of the screen, with five made-up sessions. |
| `.build/release/nyaawn film out/film.png` | Draw one cat frame by frame, as its session goes through every state. |
| `.build/release/nyaawn gif out/demo.gif` | Draw the strip in motion into a GIF, with four made-up sessions. It makes `docs/demo.gif`, the image at the top of the READMEs. |
| `.build/release/nyaawn hooks` | Print the hooks that connect Claude Code. `hooks add <file>` writes them into a settings file, and `hooks remove <file>` takes them out. Without a file, both change `~/.claude/settings.json`. |
| `.build/release/nyaawn --version` | Print the version. |
| `scripts/i18n.sh` | Check that each Japanese translation is up to date with its English file. |
| `scripts/release.sh` | Build the files of a release into `out/release`: the executable for Apple silicon and Intel, its hash, and the Homebrew formula. It uploads nothing. |

The tests cover the code that needs no screen: the cat that a directory gets, the mapping from hook events to states, the record that the hook writes, the wait for other Stop hooks, the changes to a settings file, and which poses a cat goes through after a compaction.
Run them before you commit a change to the code, and add a test with a change that a test can cover.
They do not cover the art, the motion, the window, or a click on a cat. Check those as the rules below say.
To try the hook by hand, pipe an event into it and read the record:

```sh
echo '{"session_id":"test-1","cwd":"/tmp/x","hook_event_name":"UserPromptSubmit"}' | .build/release/nyaawn hook
cat ~/Library/Application\ Support/nyaawn/sessions/test-1.json
echo '{"session_id":"test-1","hook_event_name":"SessionEnd"}' | .build/release/nyaawn hook
```

## Where things go

| Path | Content |
|---|---|
| `Sources/nyaawn/Sprites.swift` | The coats, parts, and poses of the cats, and how they are painted. |
| `Sources/nyaawn/Stage.swift` | What each cat does, frame by frame. |
| `Sources/nyaawn/Sessions.swift` | The hook, the session records, and the mapping from hook events to states. |
| `Sources/nyaawn/App.swift` | The window and the frame timer. |
| `Sources/nyaawn/Focus.swift` | What a click on a cat does: the way to the terminal of a session. |
| `Sources/nyaawn/Settings.swift` | `hooks add` and `hooks remove`: changes to the settings file of Claude Code, as text. |
| `Sources/nyaawn/Install.swift` | `install` and `uninstall`: the installed copy and the login item. |
| `Sources/nyaawn/Tools.swift` | `sheet`, `snapshot`, `film`, `gif`, and `demo`. |
| `Sources/nyaawn/Version.swift` | The version of the build. |
| `Tests/nyaawnTests/` | The tests. |
| `docs/` | The design notes, and the images in the READMEs. |
| `scripts/` | Checks of this repository, the build of a release, and `install.sh`, which users run to install without Homebrew. |
| `.github/workflows/` | The workflow that runs the tests on every pull request, and the one that builds a release. |
| `.github/dependabot.yml` | The setting that makes Dependabot open a pull request when an action in a workflow has a newer version. |
| `SECURITY.md` | How to report a vulnerability, and what the app touches. Change it when the app touches something else. |
| `out/` | Images that you draw while you work. Git ignores it. |

## Rules

- **Look at the art before the user does.** After any change to the art, draw `sheet` and `snapshot`, and look at the images yourself, at actual size (1 pixel = 3 pt) too. After a change to the motion, draw `film` as well. When the change shows in the GIF of the READMEs, draw `gif` too, look at its frames, and copy it to `docs/demo.gif`. Then open them for the user with `open out/sheet.png`.
- **Keep each directory's cat.** `lookFor` picks the coat and the parts from a hash of the working directory. A change to `allCoats` or to the order of the picks gives every user different cats. When a change does that, say so in the release notes. The tests in `LooksTests.swift` fail when the cat of a directory changes. Change what they expect only together with that note.
- **Build for every setup, not for one.** People run sessions in many terminals, multiplexers, and editors. Make the part that works in all of them first, and add what one of them needs as a small piece that the others can do without. Say which setups you tested, and which you did not.
- **Never slow down a session.** Claude Code runs the hook on every tool call. Keep the hook to reading stdin and writing one file, register it with `"async": true`, and never print anything from it. Today it takes about 7 ms.
- **Install only a build that you have checked.** The hooks of every session and the app on screen run the installed copy, not the build. `install` replaces both at once, and the cats walk in again.
- **Ask before you change `~/.claude/settings.json`.** It holds the user's settings for every session, not only for this repository. To try `hooks add`, `hooks remove`, or `install --hooks`, give a copy of the file, or set `CLAUDE_CONFIG_DIR` to a scratch folder.
- **Change a user's settings file as text.** People keep it under version control. `Settings.swift` inserts and deletes text at the places that it has located, so the keys keep their order and the file its formatting, and `hooks remove` gives back the file as it was. Do not read the file into a dictionary and write it back.
- **Keep open work in the issues on GitHub.** A task, a known fault, an open question, or something that is not yet verified is an issue, not an entry in a list in a document. Write issues in English. Record what you find, try, or decide for an issue in a comment on that issue, not in `docs/design.md`, and close the issue when it is settled. `docs/design.md` changes when the way the app works changes.
- **Pin each action in a workflow to a full commit SHA**, with its version in a comment after it, as in `actions/checkout@<sha> # v7.0.1`. The repository refuses to run a workflow that names an action by a tag or a branch.
- Do not draw or name the cats after an existing work or character, such as Nyan Cat.
- This repository is public, and so are its issues and their comments. Keep out of all of them what must not be public: real names, email addresses other than GitHub's noreply addresses, paths or files from your own machine, and the names or contents of other projects on it.

## Language

- Code, comments, the text that the app prints or draws, commit messages, and issues are in English.
- Each document `foo.md` is in English and is the source. Its Japanese translation `foo.ja.md` sits next to it. Change both in the same commit, the English file first. When the Japanese text is up to date, run `scripts/i18n.sh stamp`, which records the hash of the English file in the last line of the translation.
- Write the Japanese in the plain style (である), not the polite style (です・ます), and follow `.claude/skills/japanese-tech-writing/SKILL.md`. Keep identifiers, commands, and paths as they are. Use the terms in the table below, and add a term to it before you use a new one.
- `CLAUDE.md` only imports this file, and files under `.claude/` are instructions for tools. Neither has a translation.
- Talk with the user in Japanese.

| English | Japanese |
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

## Commits and pushes

- Write commit messages with an imperative subject line, and a body that says why.
- Commit as ma-chisuke, with the GitHub noreply address. The local Git settings of this clone set both.
- Push only after the user agrees.
- `main` takes a change only through a pull request, and only after its check `test` has passed. Work on a branch. Nobody can push to `main`, force-push it, or move a release tag.
- GitHub merges a pull request as one commit (a squash). The subject of that commit is the title of the pull request, and its body is the messages of the commits. Write the title as you write the subject of a commit.

## Releases

- The version is in `Sources/nyaawn/Version.swift`. A release is the tag `v<version>` on the commit that sets it.
- A pushed tag starts the workflow in `.github/workflows/release.yml`. It runs the tests, builds the files with `scripts/release.sh`, and makes a draft of the release. A tag is a push: push it only after the user agrees.
- The user publishes the draft. Write its notes for the people who use the app, and say there when the cat of a directory changes.
- A published release cannot change: GitHub locks its tag and its files. Before the user publishes the draft, download `nyaawn.rb` and the archive from it, and check them. A fault that shows later needs a new version.
- Then copy `nyaawn.rb` from the release to `Formula/nyaawn.rb` in the tap, `ma-chisuke/homebrew-nyaawn`.
- The formula and `scripts/install.sh` download a published release, and only from a public repository. To try them before that, give them the files of `scripts/release.sh`: set `NYAAWN_RELEASE_URL` to a `file://` URL of `out/release` for the script, and put the formula with such a `url` into a tap that you make with `brew tap-new` and remove again.
