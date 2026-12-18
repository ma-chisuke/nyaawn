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
It is open source from the start.

## Decisions

- **Mac only, in Swift.** This makes it easier to polish the animation and to handle full-screen apps and several displays. The app paints with Core Graphics into a transparent AppKit window. It does not use SpriteKit, because pixel art at 10 frames per second does not need it.
- **Claude draws the cats.** The owner asked for cats with charm. The art is data in the code: each part is rows of characters, one character per pixel.
- **Small chibi pixel art, about 16 pixels tall.** The face looks to the front, and the lines are dark brown. The owner turned down two vector styles, then chose this one from seven samples. One pixel is 3 pt on screen, so a cat is about 50 pt. The scale is a whole number, so the pixels stay sharp.
- **Small cats, and many kinds.** Both were requests from the owner. There are 24 coats, and parts such as eye shapes, folded ears, long fur, collars, and glasses combine with them.
- **The stretch is a cat that sits up tall and yawns.** The owner found the first stretch odd. A bow with the rump raised came next, but at 16 pixels, seen from the front, it looked like a mound rather than a stretch.
- **The same working directory always gets the same cat,** so that people can learn which cat belongs to which repository.
- **The name is nyaawn** (2026-12-19). It is said like "nyaan" (ニャーン): a cat's "nya" and a "yawn", for the cat that stretches and yawns when its work is done. The owner chose it from about 40 candidates. No notable project on GitHub or Homebrew uses the name.
- **Public from the start, under the MIT license.**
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
| idle | Sits and blinks, and grooms now and then. |
| working | Sits and blinks, grooms, or paces a little. |
| waiting | Meows under a "!" bubble, with the name of the repository. |
| done | Stretches and yawns, then curls up and sleeps. |

The hook events and their fields were checked against the [hooks reference](https://code.claude.com/docs/en/hooks) on 2026-12-19.
On macOS, Claude Code runs a hook command with `sh -c`.

A session can end without `SessionEnd`, for example when its terminal is closed.
For that case, the hook stores in the record the ID of the Claude Code process that ran it: `ownerPID` walks up from the hook's parent process and skips shells.
The app removes a record when that process is gone, or when the record has not changed for 12 hours.

## How the art is built

- Each part (head, body, tail, legs) is rows of characters, one per pixel. A character names a place, not a color: `B` fur, `L` chest, `J` muzzle, `A` and `X` ears, `p` and `q` patches, `E` and `e` eyes, `C` collar, and so on. The full list is in the comment that starts with `// Characters:` in `Sprites.swift`.
- For each coat, `paint` turns the places into colors. A Siamese, for example, gets dark ears, muzzle, paws, and tail.
- A part placed with `stamp(..., occluding: true)` turns the cells of other parts that it touches into lines (`O`). So when the head goes over the body, the line of the chin appears by itself.
- `render` adds the outer outline, in the line color of the coat.
- Sprites are placed by the column that `headCenter` returns, so the face stays still when the pose changes. A new pose needs an entry there.
- `lookFor` picks the coat and the parts from a hash of the working directory. See "Keep each directory's cat" in [AGENTS.md](../AGENTS.md).

## Open questions

- Which agents to support: Claude Code only, or Codex and others too.
- How to ship the app: an app bundle, a Homebrew cask, or both, and how to start it at login.
- How to install the hooks. Today `nyaawn hooks` only prints them. A command such as `nyaawn install` could write them into the settings file.

## Not yet verified

- Whether the hooks arrive as expected in real Claude Code sessions, in particular the types of `Notification`, the `Interrupt` event, and the order of async hooks.
- Whether `ownerPID` finds the Claude Code process. The tests ran the hook from a shell, not from Claude Code.
- Whether the cats show over full-screen apps and on other Spaces.
- How much CPU the app uses. It repaints the whole strip, pixel by pixel, every 0.1 seconds.

## Next steps

1. Connect real sessions. Ask the user, then add the output of `nyaawn hooks` to their `~/.claude/settings.json`. Then check each item under "Not yet verified".
2. Click a cat to return to the terminal of its session. Today the window passes every click through, so it needs a way to take only the clicks on cats.
3. Support several displays and full-screen apps.
4. Build an app bundle that can start at login, and a command that installs the hooks.
5. Prepare the READMEs for a release, with a GIF of the cats in motion.
