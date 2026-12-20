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
The pointer over a cat shows the name of its repository in full. The app reads the position of the pointer on each frame, and the window still passes every click through.

The hook events and their fields were checked against the [hooks reference](https://code.claude.com/docs/en/hooks) on 2026-12-19.
On macOS, Claude Code runs a hook command with `sh -c`.

A session can end without `SessionEnd`, for example when its process is killed.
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
- How to ship the app: a Homebrew formula that builds it, an app bundle, or both. A bundle will matter when the app needs a permission that macOS gives to a bundle, as a click on a cat may.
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

## Not yet verified

- `StopFailure`, `PermissionDenied`, and the notification types `elicitation_dialog`, `elicitation_url_dialog`, and `agent_needs_input`. None of them occurred in the test sessions.

## Next steps

Real sessions are connected, and the app is installed on the owner's Mac (2026-12-20).
The owner's `~/.claude/settings.json` has the hooks, and they run the installed copy.

1. Click a cat to return to the terminal of its session. Today the window passes every click through, so it needs a way to take only the clicks on cats.
2. Support several displays. Decide whether to keep the cats in place while the Spaces slide: that seems to need a private API, and nobody has tried it.
3. Write the hooks into the settings file from a command, without changing the order of its keys.
4. Check everything once, and prepare the READMEs for the release, with a GIF of the cats in motion. Then make the repository public again.
