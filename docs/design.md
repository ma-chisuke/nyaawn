# Design and status

This page is for people who work on nyaawn.
It records what has been decided and why, how the app works, and what is left to do.
The first version was built in one session on 2026-12-19, and the work continues from this page.

## Goal

nyaawn puts a pixel-art cat at the bottom of the Mac screen for each Claude Code session.
Each cat acts out the state of its session: working, waiting for the user, or done.
The number of cats tells how many sessions are running.

Many projects on GitHub share the idea: pets that react to Claude Code, a pet for each session, and cats.
All of them are small, and none has spread widely, so the idea alone does not set nyaawn apart.
nyaawn aims to stand out by how well its cats are drawn and move, how easy it is to install, and how pleasant it is to use.
It will be open source.

## Decisions

- **Mac only, in Swift.** This makes it easier to polish the animation and to handle full-screen apps and several displays. The app paints with Core Graphics into a transparent AppKit window. It does not use SpriteKit, because pixel art at 10 frames per second does not need it.
- **Claude draws the cats.** The owner asked for cats with charm. The art is data in the code: each part is rows of characters, one character per pixel.
- **Small chibi pixel art, about 16 pixels tall.** The face looks to the front, and the lines are dark brown. The owner turned down two vector styles, then chose this one from seven samples. One pixel is 3 pt on screen, so a cat is about 50 pt. The scale is a whole number, so the pixels stay sharp.
- **Small cats, and many kinds.** Both were requests from the owner. There are 24 coats, and parts such as eye shapes, folded ears, long fur, collars, and glasses combine with them.
- **The stretch is a cat that sits up tall and yawns.** The owner found the first stretch odd. A bow with the rump raised came next, but at 16 pixels, seen from the front, it looked like a mound rather than a stretch.
- **The strip answers three questions, in this order** (2026-12-20): which sessions call the user, which have finished and wait for the next instruction, and which still work. In the first real sessions, the owner could not tell why there were two cats, or whether a sleeping cat had anything to do with its session. So the two states that need the user each get a bubble, a cat whose session has just finished stays awake, and a working cat types on a laptop. The working cat stays in place: it is the most common state, and motion across the strip would draw the eye away from the user's work. At first the working cat played with a ball of yarn. The owner pointed out that a cat at play does not look like a session at work. The name also asks for work: it is about a cat that yawns when its work is done.
- **A click on a cat goes to the terminal of its session, in whatever setup the session runs** (2026-12-20). The owner asked that nothing be made for their own Mac alone, where the sessions run in herdr inside iTerm2. So the app does not look for one terminal. It walks up from the Claude Code process of the session and acts on what it meets, as "How a click finds the terminal" describes. Bringing the app that hosts the session to the front works in every setup. Selecting the pane or the tab needs code for each multiplexer and each terminal app, and each such piece is small and optional.
- **The same working directory always gets the same cat,** so that people can learn which cat belongs to which repository.
- **The name is nyaawn** (2026-12-19). It is said like "nyaan" (ニャーン): a cat's "nya" and a "yawn", for the cat that stretches and yawns when its work is done. The owner chose it from about 40 candidates. No notable project on GitHub or Homebrew uses the name.
- **The app runs from a copy in Application Support, and launchd starts it at login** (2026-12-20). `nyaawn install` copies the executable to `~/Library/Application Support/nyaawn/bin/nyaawn` and adds a launch agent, which starts the app at each login and again after a crash. The hooks run the same copy. Before this, the app lived in a terminal, and the hooks ran the build output, so every build changed the hook of every session at once. A launch agent needs no app bundle, so the bundle stays an open question.
- **Private until the app works well, then public again under the MIT license** (2026-12-19). The repository was public at first. The owner decided to make it private, to raise the quality first, and to check everything once before it goes public again.
- **Documents in English, each with a Japanese translation next to it,** as in the owner's other projects. The rules are in [AGENTS.md](../AGENTS.md).

## How it works

1. A Claude Code hook runs `nyaawn hook`. The hook reads the event's JSON from stdin (`session_id`, `cwd`, `hook_event_name`, and more) and writes the state of the session to `~/Library/Application Support/nyaawn/sessions/<session_id>.json`. It writes a temporary file and renames it, so the app never reads a half-written file.
2. The app reads the records every 0.5 seconds. It adds a cat for a new session, sends a cat home when its record is gone, and updates the others. It draws 10 frames per second.
3. The hooks run with `"async": true`, so Claude Code does not wait for them. They can finish out of order, so the hook never overwrites a record that is newer than its own event.

| Hook event | State |
|---|---|
| `SessionStart` | The previous state, or idle |
| `UserPromptSubmit`, `PostToolUse`, `PostToolUseFailure`, `PermissionDenied`, `SubagentStart` | working |
| `PreToolUse` | working, or waiting when the tool is `AskUserQuestion` |
| `PermissionRequest`, `Elicitation` | waiting |
| `Notification` | waiting when `notification_type` is `permission_prompt`, `elicitation_dialog`, `elicitation_url_dialog`, or `agent_needs_input`. Other types, such as `idle_prompt`, change nothing. |
| `Stop`, `StopFailure` | done |
| `Interrupt` | idle |
| `SessionEnd` | The record is removed, and the cat walks away. |

After `PostToolUseFailure` and `StopFailure`, the cat bristles once.
The `flash` field of the record holds the time of the failure, so the app can tell a new failure from one that it has already shown.

| State | The cat |
|---|---|
| idle | Sits and blinks, and grooms now and then. After 3 minutes it curls up and sleeps. |
| working | Types on a laptop with one paw, in place, while lines of code scroll up the screen. Now and then it stops to think, with a paw at its mouth. |
| waiting | Meows under a "!" bubble that bounces, with the name of the repository. |
| done | Stretches and yawns, then sits under a check-mark bubble, with the name of the repository. After 10 minutes it curls up and sleeps. |

A sleeping cat therefore means that nothing has happened in its session for a while.
The pointer over a cat shows the name of its repository in full. The app reads the position of the pointer on each frame.

The hook events and their fields were checked against the [hooks reference](https://code.claude.com/docs/en/hooks) on 2026-12-19.
On macOS, Claude Code runs a hook command with `sh -c`.

A session can end without `SessionEnd`, for example when its process is killed.
For that case, the hook stores in the record the ID of the Claude Code process that ran it: `ownerPID` walks up from the hook's parent process and skips shells.
The app removes a record when that process is gone, or when the record has not changed for 12 hours.

## How a click finds the terminal

The window takes only the clicks on what is drawn: a cat, its bubble, its label, or its laptop.
macOS does this by itself for a transparent window, as long as `ignoresMouseEvents` is never set: it gives the window the clicks on pixels that are drawn, and passes the others to the window below.
The first attempt set `ignoresMouseEvents` to true and turned it off while the pointer was on a cat. No click arrived that way: once the value has been true, setting it to false brings no clicks.

A click belongs to the nearest cat.
The app then walks up from the Claude Code process of that session, whose ID is in the record, from each process to the one that started it. It acts on three kinds of process:

1. **The server of a terminal multiplexer that holds the session.** The app selects the pane of the session with the multiplexer's own command. It goes on from the multiplexer's client, because the pane is drawn where the client runs. The app knows tmux and herdr.
2. **An app with windows.** The app brings it to the front, and the walk ends. This step knows nothing about the terminal, so it works with every terminal and editor.
3. **A terminal app that can be scripted.** For iTerm2 and Terminal, an AppleScript selects the tab that runs one of the terminal devices that the walk met. macOS asks the user once whether nyaawn may control that app.

The app reads the environment of the Claude Code process from the kernel when the click arrives. So the hook stores nothing for the click, and stays as fast as it was.

A variable in that environment does not prove that a multiplexer holds the session.
A multiplexer's server passes the variables of the place where it started on to everything that it runs: a tmux server that was started inside herdr gives `HERDR_PANE_ID` to all of its panes.
So a multiplexer counts only when its server is among the processes above the session.
For the same reason, the app that hosts the session comes from the processes. `__CFBundleIdentifier` names it only when the walk ends without an app, which happens when a server runs and no client shows it.

Several clients can show one session, each in a window of its own. Then the tab script takes the window in front, so that a user who already looks at the session stays there.

`nyaawn focus <session_id>` asks the running app to do what a click does. With `--here`, the command does it in its own process and prints each step.
The app writes the steps of the last click to `~/Library/Application Support/nyaawn/focus.log`.

## How the art is built

- Each part (head, body, tail, legs) is rows of characters, one per pixel. A character names a place, not a color: `B` fur, `L` chest, `J` muzzle, `A` and `X` ears, `p` and `q` patches, `E` and `e` eyes, `C` collar, and so on. The full list is in the comment that starts with `// Characters:` in `Sprites.swift`.
- For each coat, `paint` turns the places into colors. A Siamese, for example, gets dark ears, muzzle, paws, and tail.
- A part placed with `stamp(..., occluding: true)` turns the cells of other parts that it touches into lines (`O`). So when the head goes over the body, the line of the chin appears by itself.
- `render` adds the outer outline, in the line color of the coat.
- Sprites are placed by the column that `headCenter` returns, so the face stays still when the pose changes. A new pose needs an entry there.
- `lookFor` picks the coat and the parts from a hash of the working directory. See "Keep each directory's cat" in [AGENTS.md](../AGENTS.md).

## Open questions

- Which agents to support: Claude Code only, or Codex and others too.
- How to ship the app: a Homebrew formula that builds it, an app bundle, or both. A bundle will matter when the app needs a permission that macOS gives to a bundle. To select a tab, a click needs the permission to control the terminal app. That worked without a bundle on the owner's Mac, but nobody has recorded how the prompt names a program that has no bundle.
- How to install the hooks. Today `nyaawn hooks` only prints them, and `nyaawn install` leaves the settings file alone. A command that writes them must keep the order of the keys in the file, which `JSONSerialization` does not: people keep this file under version control.
- Whether to register `SubagentStart` and `Elicitation`. The hook maps both to a state, but `nyaawn hooks` does not print them, so they never arrive.

## Verified in real sessions

These were checked on 2026-12-19 with Claude Code 2.1.353.
Two test sessions were driven through a terminal, one in the auto permission mode and one in the default mode, and a second hook logged every event next to the record.

- **The events arrive, and the record follows them in order.** After each of the 32 events, the record held the state of that event. The closest pair was `PreToolUse` and `PermissionRequest`, 30 to 190 ms apart. One run of the hook takes about 7 ms. Two hooks that were started by hand 0 to 80 ms apart, 240 times, never left the older state.
- **A permission prompt** sends `PermissionRequest` at once, and the `permission_prompt` notification about 6 seconds later. In the auto permission mode no prompt appeared, and neither event arrived.
- **`AskUserQuestion`** sends `PreToolUse` and then `PermissionRequest`.
- **`Interrupt`** arrives when the user presses Esc while a tool runs, and when the user rejects a permission prompt with Esc. `PostToolUseFailure` does not follow for the tool that was interrupted.
- **`idle_prompt`** arrived 10 seconds after one `Stop`, and did not arrive within 13 seconds after another. It leaves the state as it is.
- **A failing command** sends `PostToolUseFailure`, and the record gets its `flash`.
- **Closing the terminal sends `SessionEnd`,** and the record was gone 0.4 seconds later. After `kill -9` no `SessionEnd` arrives, and the app removed the record once the process was gone.
- **`ownerPID` finds the Claude Code process.** In the two test sessions and in a third session, the record held the ID of the `claude` process.
- **A running session picks up new hooks.** The session that added the hooks to `settings.json` sent events from its next tool call, without a restart.
- **The cats show over a full-screen app and on another Space.** The owner's screen recording shows both. While the Spaces slide, the cats are gone for about 0.3 seconds: the window is drawn in only one Space at a time, and comes in with the new one.
- **The login item.** After `install`, launchd runs the app. It came back 9 seconds after `kill -9`, and a second `install` replaced it.
- **CPU.** On an Apple M2 with a 2560 x 1664 display, the app uses 0.4% of one core with no cats, 1.0% with two cats, and 2.6% with the four cats of `demo`. It holds 12 to 17 MB of memory.

### A click on a cat

These were checked on 2026-12-20 on macOS 15.7, with iTerm2 3.7.10, herdr 0.9.5, Terminal, and tmux 3.8a.
The clicks were mouse events sent through the system, and the other requests used `nyaawn focus`, which the running app carries out.
Apart from the three real sessions, the sessions were made up: a small program ran the hook and then stayed, in place of Claude Code.

- **herdr inside iTerm2.** A click on each cat of three real sessions selected the pane of its own session.
- **Clicks next to the cats pass by.** Clicks on four empty points of the strip did not arrive at the app. A stand-in window with the same settings got the clicks on a square that it drew, also after the square had moved, and none next to it.
- **Two windows that show one herdr server.** The window that was in front stayed in front, whichever of the two it was.
- **Tabs of iTerm2, without a multiplexer.** With two made-up sessions in two tabs of one window, each request selected the tab of its session.
- **Terminal.** A request brought the window of a made-up session to the front, from behind another window of Terminal and with iTerm2 active.
- **tmux in Terminal, with a server that was started inside herdr in iTerm2.** A request selected a pane in another tmux window, and brought Terminal to the front, not iTerm2. For a pane in a tmux session that no client showed, the client switched to that session. With no client at all, iTerm2 came to the front, as the app that had started the server, and nothing more happened.
- **Time.** A request takes about 0.3 seconds. The first request to iTerm2 took 6 seconds, and the first to Terminal took 13. During those, macOS showed its permission prompt, and the owner allowed it. Nobody wrote down what the prompt said.
- **The environment of Apple's own programs cannot be read.** A stand-in session in `/usr/bin/perl` showed no variables, so the click could not find its multiplexer. Claude Code's environment can be read.

## Not yet verified

- A click on a cat whose session runs in another terminal or editor: Ghostty, WezTerm, kitty, Alacritty, Warp, or the terminal of VS Code or of a JetBrains IDE. The app should come to the front, and the window or tab should stay as it is, because the app has no code for them. Nobody has tried one.
- tmux in iTerm2, tmux with several clients, a multiplexer inside another, and split panes of iTerm2. Zellij and GNU Screen have no code.
- What the permission prompt of macOS says, and a click after the user has refused it. The tab step should fail, and the app should still come to the front.
- `StopFailure`, `PermissionDenied`, and the notification types `elicitation_dialog`, `elicitation_url_dialog`, and `agent_needs_input`. None of them occurred in the test sessions.

## Next steps

Real sessions are connected, and the app is installed on the owner's Mac (2026-12-20).
The owner's `~/.claude/settings.json` has the hooks, and they run the installed copy.

1. Try the click on a cat in more terminals and editors, and add code where bringing the app to the front is not enough.
2. Support several displays. Decide whether to keep the cats in place while the Spaces slide: that seems to need a private API, and nobody has tried it.
3. Write the hooks into the settings file from a command, without changing the order of its keys.
4. Check everything once, and prepare the READMEs for the release, with a GIF of the cats in motion. Then make the repository public again.
