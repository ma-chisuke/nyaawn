# nyaawn

[日本語](README.ja.md)

![Pixel-art cats at the bottom of a screen, in motion: a tuxedo, an orange tabby, a gray tabby, and a white cat. Three type on small laptops, and a fourth walks in and starts to type. One meows under a "!" bubble and a label that reads web-app. One bristles, then stretches, yawns, and sits under a check-mark bubble and a label that reads api-server. One coughs up a hairball. One waits under an hourglass bubble and a label that reads shop. At the end, one walks off.](docs/demo.gif)

nyaawn puts a pixel-art cat at the bottom of your Mac screen for each Claude Code session.
Each cat acts out what its session is doing.

| The session | The cat |
|---|---|
| starts | walks in from the right edge and sits down |
| is working | types on a laptop |
| asks for permission or for an answer | meows under a "!" bubble, with the name of the repository |
| has a tool call that fails | bristles |
| stops at an error, such as a server error or a login that has run out | bristles, then meows under the "!" bubble |
| compacts its context | coughs up a hairball |
| stops at a usage limit | waits under an hourglass bubble, with the name of the repository |
| finishes a response | stretches and yawns, then sits under a check-mark bubble, with the name of the repository |
| has had nothing to do for a while | curls up and sleeps |
| ends | walks off to the right |

A cat's coat and parts (eyes, ears, tail, collar, and more) come from the working directory, so a repository always gets the same cat.
There are 24 coats.
Point at a cat to see the name of its repository.
Click a cat to go to the terminal of its session: nyaawn brings the app that hosts the session to the front.
With tmux or herdr it also selects the pane, and with iTerm2 or Terminal the tab. In iTerm2 it selects the pane of a split tab too. For the tab, macOS asks once whether nyaawn may control the terminal app.

> [!NOTE]
> nyaawn is at its first version. It runs with real Claude Code sessions on its author's Mac, and nowhere else yet.

## Install

nyaawn runs on macOS 13 or later, on Apple silicon and on Intel. It shows the sessions of [Claude Code](https://code.claude.com/docs).

### With Homebrew

```sh
brew install ma-chisuke/nyaawn/nyaawn
nyaawn install
```

### Without Homebrew

```sh
curl -fsSL https://raw.githubusercontent.com/ma-chisuke/nyaawn/main/scripts/install.sh | sh
```

The script downloads the latest release, checks its hash, and runs `nyaawn install` from it.
It does not put `nyaawn` on your `PATH`. Where this page says `nyaawn`, run the installed copy by its path: `~/Library/Application\ Support/nyaawn/bin/nyaawn`.

Take one of these two ways, and do not download the release with a browser. The executable is not notarized by Apple, and macOS blocks such a file when a browser downloaded it.

### What `nyaawn install` does

- It copies the executable to `~/Library/Application Support/nyaawn/bin/nyaawn`. The app and the hooks run this copy.
- It adds a launch agent, which starts the app now, at each login, and again after a crash. macOS shows the notice "Background Items Added" once.
- It asks whether to connect Claude Code, by adding hooks to `~/.claude/settings.json`. See [Connect Claude Code](#connect-claude-code).

The app has no Dock icon. A cat walks in when a Claude Code session starts or sends its next event.
To see cats at once, run `nyaawn demo`, which shows made-up sessions for about a minute.

### Upgrade

```sh
brew upgrade nyaawn
nyaawn install  # Replace the copy that the app and the hooks run.
```

Without Homebrew, run the script again.

After an upgrade, macOS shows the notice "Background Items Added" once more, at your next login.

### Uninstall

```sh
nyaawn uninstall  # Stop the app, and remove the copy and the launch agent. It asks whether to remove the hooks too.
brew uninstall nyaawn
```

`nyaawn uninstall` leaves the folder `~/Library/Application Support/nyaawn/`, which holds the records of sessions, a log of clicks, and a backup of your settings file. Delete it if you like.

### Build from source

You need Swift 5.9 or later. The Xcode Command Line Tools are enough.

```sh
swift build -c release
.build/release/nyaawn install  # Install the build.
```

Run `install` again after a build to install the new build.
To try a build without installing it, run `.build/release/nyaawn`, and stop it with Ctrl-C.

## Connect Claude Code

Claude Code tells nyaawn about its sessions through hooks in its settings file (`~/.claude/settings.json`).
`nyaawn install` asks whether to add them. You can also add and remove them yourself:

```sh
nyaawn hooks add     # Add the hooks to the settings file.
nyaawn hooks remove  # Remove them again.
nyaawn hooks         # Only print them, to add them by hand.
```

Once the hooks are there, the events of every session reach the cats.
The hooks run the installed copy, so a newer version or build does not change what they do until you run `nyaawn install` again.

`hooks add` changes nothing else in the file. It keeps the order of your keys and your formatting, and adds its hooks at the end of each event, so a diff shows only added lines.
`hooks remove` takes out exactly those hooks, which gives back the file as it was.
When a newer nyaawn knows one more event or writes its hooks in another way, `hooks add` adds the hook for that event only and changes the command of the others where they are, and `install` offers to do so.
Both follow a symbolic link, and save the file as it was before to `~/Library/Application Support/nyaawn/settings.backup.json`.
A file that is not plain JSON is left alone.

- Each hook runs `nyaawn hook`, and does nothing when the installed copy is gone. It reads the event's JSON from stdin, writes a record for the session in `~/Library/Application Support/nyaawn/sessions/`, and prints nothing.
- The hooks have `"async": true`, so Claude Code does not wait for them.
- If a session ends without its end hook, for example because its process was killed, the app sees that the session's Claude Code process is gone and sends the cat home.

## Check the art

```sh
.build/release/nyaawn sheet out/sheet.png        # Every coat, part, and pose
.build/release/nyaawn snapshot out/snapshot.png  # The strip at the bottom of the screen
.build/release/nyaawn film out/film.png          # One cat frame by frame, through every state
```

The cats are data in `Sources/nyaawn/Sprites.swift`: rows of characters, one character per pixel.

## Not yet done

The [issues](https://github.com/ma-chisuke/nyaawn/issues) hold the open work. The main gaps are these:

- Selecting the window or the tab in terminals other than iTerm2 and Terminal (today a click only brings the app to the front)
- Displays other than the main one
- Staying in place while you switch between Spaces (today the cats are gone for a moment)

## License

[MIT](LICENSE)
