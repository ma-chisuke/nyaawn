# Design and status

This page is for people who work on nyaawn.
It records what has been decided and why, how the app works, and what has been verified.
What is left to do is in the [issues on GitHub](https://github.com/ma-chisuke/nyaawn/issues).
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
- **The name is nyaawn** (2026-12-19). The owner chose it from about 40 candidates. No notable project on GitHub or Homebrew uses the name.
- **The app runs from a copy in Application Support, and launchd starts it at login** (2026-12-20). `nyaawn install` copies the executable to `~/Library/Application Support/nyaawn/bin/nyaawn` and adds a launch agent, which starts the app at each login and again after a crash. The hooks run the same copy. Before this, the app lived in a terminal, and the hooks ran the build output, so every build changed the hook of every session at once. A launch agent needs no app bundle, so whether to ship one is still open ([issue 7](https://github.com/ma-chisuke/nyaawn/issues/7)).
- **A cat waits under an hourglass when its session stopped at a limit** (2026-12-20). A session of the owner hit the weekly usage limit, did nothing for more than two hours, and went on by itself when the limit was over. All that time its cat showed the check mark, as if the answer were there. The owner chose the hourglass bubble from five samples, among them an empty food bowl and a laptop with a flat battery: it says that time will settle this. The sand runs through once in three seconds, slowly, because nothing here calls the user. The cat does not bristle and does not nap, so that the hourglass stays over a cat that sits. Other errors that end a turn have their own decision, below.
- **A cat calls the user when its session stopped at an error** (2026-12-22). A server error, a login that has run out, or a billing problem ends a turn before the answer is there, and the session goes on only when the user does something: tries again, logs in, or pays. Until now the cat bristled and then sat under the check mark, which says that the answer is there. The same mismatch had led to the hourglass. The owner chose the "!" bubble over a bubble of its own for errors: the "!" already means that the session waits for the user, and it needs no new art. The cat still bristles first.
- **A cat coughs up a hairball when its session has compacted its context** (2026-12-20). An idea of the owner: a compaction is the session getting rid of what has piled up, as a cat does with its fur. It is a one-time reaction like the bristle, not a state: the three compactions of one long session each took less than 0.1 seconds, so there is nothing to show while one runs. The cat heaves three times, the hairball comes out and lands at its side, and the cat looks at it for two seconds. The hairball has the color of the coat, a little darker.
- **A cat shows done only when the answer is there** (2026-12-20). A session that stops while a subagent of it still runs in the background showed the check mark, then went back to working when the subagent reported, and showed the check mark again. The owner wants the check mark to mean that it is their turn, so the cat now stays at working until the subagent has ended. A shell command in the background does not hold the cat: it can be a server that never ends, and then the cat would never show done.
- **nyaawn writes its hooks into the settings file of Claude Code, as text** (2026-12-20). Merging 12 hook groups by hand was the hardest step for a new user. `nyaawn install` asks whether to add them, and `hooks add` and `hooks remove` do it on their own. People keep this file under version control, so the change has to be as small as a careful hand would make it. Reading the file into a dictionary and writing it back would reorder its keys and reformat it. So `Settings.swift` finds where each value begins and ends, and inserts or deletes text only there: a diff shows added lines only, and removing the hooks gives back the file byte for byte. One exception: a list that was already empty under `hooks` goes away with the hooks. When the file has the hooks of an older nyaawn, only the hooks for the new events are added and only the text of an older command is changed, so the hooks that are there keep their place and their form. The command of a hook tests that the installed copy is there before it runs it (`[ ! -x '<path>' ] || exec '<path>' hook`): after a user has deleted the copy by hand, the plain command made Claude Code show "hook failed" on every event of every session. `exec` puts the hook in the place of the shell, so the test costs no process, and the hook takes as long as before. Without a terminal, `install` and `uninstall` leave the file alone unless `--hooks` is given, so that a script or an agent cannot change a user's settings by accident.
- **nyaawn ships as one executable, by Homebrew and by an install script** (2026-12-20). A release holds one executable for Apple silicon and Intel, built by a workflow, with an ad-hoc signature. A formula in the owner's tap installs it, and `scripts/install.sh` does the same for people without Homebrew. Neither way puts the quarantine attribute on the file, so macOS runs it without notarization, and the owner needs no paid Apple developer account. Both leave the last step to `nyaawn install`, because Homebrew does not let a formula write into the user's Library. An app bundle, signed and notarized, is what the most used tools of this kind ship. It waits until people ask for a download without a terminal, or until macOS turns out to ask again for the permission to control the terminal app after every upgrade: an ad-hoc signature gives each build its own identity. A Claude Code plugin would carry only the hooks, which `nyaawn install` already writes after one question, and of 16 similar tools one uses a plugin for them. The workflow makes a draft of the release, so that a person reads the notes before anyone can download it.
- **Public under the MIT license, after two days as a private repository** (2026-12-21). The repository was public at first. On 2026-12-19 the owner made it private, to raise the quality first, and to check everything once before it goes public again. After that check it became public again, together with the release 0.1.0.
- **Documents in English, each with a Japanese translation next to it,** as in the owner's other projects. The rules are in [AGENTS.md](../AGENTS.md).

## How it works

1. A Claude Code hook runs `nyaawn hook`. The hook reads the event's JSON from stdin (`session_id`, `cwd`, `hook_event_name`, and more) and writes the state of the session to `~/Library/Application Support/nyaawn/sessions/<session_id>.json`. It writes a temporary file and renames it, so the app never reads a half-written file.
2. The app reads the records every 0.5 seconds. It adds a cat for a new session, sends a cat home when its record is gone, and updates the others. It draws 10 frames per second.
3. The hooks run with `"async": true`, so Claude Code does not wait for them. They can finish out of order, so the hook never overwrites a record that is newer than its own event.

| Hook event | State |
|---|---|
| `SessionStart` | The previous state, or idle. With `source: "compact"`, the cat also coughs up a hairball. |
| `UserPromptSubmit`, `PostToolUse`, `PostToolUseFailure`, `PermissionDenied` | working |
| `PreToolUse` | working, or waiting when the tool is `AskUserQuestion` |
| `PermissionRequest`, `Elicitation` | waiting. `Elicitation` arrives when an MCP server asks the user for input, 6 seconds before the notification about it. |
| `Notification` | waiting when `notification_type` is `permission_prompt`, `elicitation_dialog`, `elicitation_url_dialog`, or `agent_needs_input`. Other types, such as `idle_prompt`, change nothing. |
| `Stop` | done, or working while a subagent of the session still runs in the background |
| `StopFailure` | limited when `error` is `rate_limit`, and otherwise waiting |
| `Interrupt` | idle |
| `SessionEnd` | The record is removed, and the cat walks away. |

After `PostToolUseFailure` and `StopFailure`, the cat bristles once, but not after a `StopFailure` for a limit.
The `flash` field of the record holds the time of the failure, so the app can tell a new failure from one that it has already shown.

A limited session shows the hourglass until its next event that sets a state. That is `UserPromptSubmit`, when the user types or when Claude Code goes on by itself after the limit.
The hook input of a real limit has not been seen. The transcript of the session that hit the usage limit holds `error: "rate_limit"` for it, which is one of the values that the documentation of Claude Code gives for `StopFailure`. A rate limit of the API has the same value, and gets the same hourglass.
The hook input of any other error that ends a turn has not been seen either. A session with such an error calls the user until its next event that sets a state, which is `UserPromptSubmit` when the user tries again.

After a compaction, the cat coughs up a hairball once, and the `compacted` field of the record holds the time in the same way.
Claude Code sends `SessionStart` with `source: "compact"` when a compaction is over, whether the user typed `/compact` or it came by itself. nyaawn has a hook for `SessionStart` already, so this needs no new hook.
`PreCompact` is not used: in a test session it arrived twice without a compaction after it.
A turn often ends a moment after a compaction, so a hairball that is on its way comes out even when the state changes meanwhile.

| State | The cat |
|---|---|
| idle | Sits and blinks, and grooms now and then. After 3 minutes it curls up and sleeps. |
| working | Types on a laptop with one paw, in place, while lines of code scroll up the screen. Now and then it stops to think, with a paw at its mouth. |
| waiting | Meows under a "!" bubble that bounces, with the name of the repository. |
| done | Stretches and yawns, then sits under a check-mark bubble, with the name of the repository. After 10 minutes it curls up and sleeps. |

A sleeping cat therefore means that nothing has happened in its session for a while.
The pointer over a cat shows the name of its repository in full. The app reads the position of the pointer on each frame.

`Stop` does not say that the turn has ended.
Claude Code starts all the Stop hooks of a session at once, and the hook of nyaawn is only one of them.
Another one, such as a hook that runs the checks of a project, can take minutes, and can then tell Claude to go on. No event reports that: the next one is Claude's next tool call, or its next `Stop`.
So the app, not the hook, decides when a cat shows done.
After `Stop`, it looks for the other processes that the Claude Code process started within half a second of the hook, and shows working while they run.
When they ran for 3 seconds or more, the app takes them for checks, and waits 10 more seconds for Claude to go on. Hooks that end sooner, such as one that plays a sound, add no wait.

A session can also stop while a subagent that it started still runs in the background.
The input of `Stop` lists such work in `background_tasks`. When the list holds a task of type `subagent` with status `running`, the hook writes working, not done.
The session goes on by itself when the subagent ends, and also when the user stops the subagent: `UserPromptSubmit` arrives, although the user typed nothing, and the next `Stop` has an empty list.
Each tool call of the subagent writes the record again. The record keeps the time of such a `Stop` until the session goes on. If nothing touches the record for 10 minutes in that time, the app takes the subagent for gone and shows done, unless a tool call is under way, which can take longer.
A task of type `shell` does not hold the cat, because a development server never ends.
The `idle_prompt` notification ends the wait at once, because it says that Claude waits for input.
A hook that runs for more than 10 minutes no longer holds the cat.
`nyaawn watch` prints both states of each session as they change: the one in the record, and the one that the cat shows.

The hook events and their fields were checked against the [hooks reference](https://code.claude.com/docs/en/hooks) on 2026-12-19.
On macOS, Claude Code runs a hook command with `sh -c`.

A session can end without `SessionEnd`, for example when its process is killed.
For that case, the hook stores in the record the ID of the Claude Code process that ran it: `ownerPID` walks up from the hook's parent process and skips shells.
The app removes a record when that process is gone, or when the record has not changed for 12 hours.

## How a click finds the terminal

The window takes only the clicks on what is drawn: a cat, its bubble, its label, or its laptop.
macOS does this by itself for a transparent window, as long as `ignoresMouseEvents` is never set: it gives the window the clicks on pixels that are drawn, and passes the others to the window below.
The first attempt set `ignoresMouseEvents` to true and turned it off while the pointer was on a cat. No click arrived that way: once the value has been true, setting it to false brings no clicks.

A click on the name of a cat or on its laptop belongs to that cat. Both reach further towards the next cat than half the way, so the app asks them first. Any other click belongs to the nearest cat that is no more than half a place away. A click on a cat that walks home belongs to nobody.
The app then walks up from the Claude Code process of that session, whose ID is in the record, from each process to the one that started it. It acts on three kinds of process:

1. **The server of a terminal multiplexer that holds the session.** The app selects the pane of the session with the multiplexer's own command. It goes on from the multiplexer's client, because the pane is drawn where the client runs. The app knows tmux and herdr. herdr selects a pane by its name only when it knows the agent in it. For a pane that runs something else, such as tmux with the session inside, the app brings the tab of the pane into view.
2. **An app with windows.** The app brings it to the front, and the walk ends. This step knows nothing about the terminal, so it works with every terminal and editor.
3. **A terminal app that can be scripted.** For iTerm2 and Terminal, an AppleScript selects the tab that runs one of the terminal devices that the walk met, and in iTerm2 also the pane of a split tab. macOS asks the user once whether nyaawn may control that app. The script for iTerm2 selects the window last: iTerm2 names a tab by the place of its window in a list, and selecting a window changes that place. With the window first, the script selected a tab of another window.

The app reads the environment of the Claude Code process from the kernel when the click arrives. So the hook stores nothing for the click, and stays as fast as it was.

A variable in that environment does not prove that a multiplexer holds the session.
A multiplexer's server passes the variables of the place where it started on to everything that it runs: a tmux server that was started inside herdr gives `HERDR_PANE_ID` to all of its panes.
So a multiplexer counts only when its server is among the processes above the session.
For the same reason, the app that hosts the session comes from the processes. `__CFBundleIdentifier` names it only when the walk ends without an app, which happens when a server runs and no client shows it.

Several clients can show one session, each in a window of its own. Then the tab script takes the window in front, so that a user who already looks at the session stays there.
tmux lists its clients. herdr does not, so the app takes the processes that run the same program as the server, have a terminal device, and hold a socket that is connected to a socket of the server. The last condition tells the clients of one server from those of another server that runs at the same time.

`nyaawn focus <session_id>` asks the running app to do what a click does. With `--here`, the command does it in its own process and prints each step.
The app writes the steps of the last click to `~/Library/Application Support/nyaawn/focus.log`.

## How the art is built

- Each part (head, body, tail, legs) is rows of characters, one per pixel. A character names a place, not a color: `B` fur, `L` chest, `J` muzzle, `A` and `X` ears, `p` and `q` patches, `E` and `e` eyes, `C` collar, and so on. The full list is in the comment that starts with `// Characters:` in `Sprites.swift`.
- For each coat, `paint` turns the places into colors. A Siamese, for example, gets dark ears, muzzle, paws, and tail.
- A part placed with `stamp(..., occluding: true)` turns the cells of other parts that it touches into lines (`O`). So when the head goes over the body, the line of the chin appears by itself.
- `render` adds the outer outline, in the line color of the coat.
- Sprites are placed by the column that `headCenter` returns, so the face stays still when the pose changes. A new pose needs an entry there.
- `lookFor` picks the coat and the parts from a hash of the working directory. See "Keep each directory's cat" in [AGENTS.md](../AGENTS.md).

## Verified in real sessions

These were checked on 2026-12-19 with Claude Code 2.1.353.
Two test sessions were driven through a terminal, one in the auto permission mode and one in the default mode, and a second hook logged every event next to the record.

- **The events arrive, and the record follows them in order.** After each of the 32 events, the record held the state of that event. The closest pair was `PreToolUse` and `PermissionRequest`, 30 to 190 ms apart. One run of the hook takes about 7 ms. Two hooks that were started by hand 0 to 80 ms apart, 240 times, never left the older state.
- **A permission prompt** sends `PermissionRequest` at once, and the `permission_prompt` notification about 6 seconds later. In the auto permission mode no prompt appeared, and neither event arrived.
- **`AskUserQuestion`** sends `PreToolUse` and then `PermissionRequest`.
- **`Interrupt`** arrives when the user presses Esc while a tool runs, and when the user rejects a permission prompt with Esc. `PostToolUseFailure` does not follow for the tool that was interrupted.
- **`idle_prompt`** arrived 10 seconds after one `Stop`, and did not arrive within 13 seconds after another. It leaves the state as it is.
- **A failing command** sends `PostToolUseFailure`, and the record gets its `flash`.
- **A compaction** (2026-12-20) sends `PreCompact`, and when it is over `SessionStart` with `source: "compact"` and `PostCompact`, 3 to 4 seconds later. This held for a typed `/compact` and for two automatic compactions, which a test session got through a very low threshold (`CLAUDE_AUTOCOMPACT_PCT_OVERRIDE=1`). The record got its `compacted` each time.
- **Closing the terminal sends `SessionEnd`,** and the record was gone 0.4 seconds later. After `kill -9` no `SessionEnd` arrives, and the app removed the record once the process was gone.
- **`ownerPID` finds the Claude Code process.** In the two test sessions and in a third session, the record held the ID of the `claude` process.
- **A running session picks up new hooks.** The session that added the hooks to `settings.json` sent events from its next tool call, without a restart.
- **The cats show over a full-screen app and on another Space.** The owner's screen recording shows both. While the Spaces slide, the cats are gone for about 0.3 seconds: the window is drawn in only one Space at a time, and comes in with the new one.
- **The login item.** After `install`, launchd runs the app. It came back 9 seconds after `kill -9`, and a second `install` replaced it. After a logout and a login, the app ran again 16 seconds after the login (2026-12-21).
- **An app that `install` cannot stop** (2026-12-20). The app writes its process ID into its lock file, and `install` stops the app with that ID. An app of the first version wrote none. With a process that held the lock and had written no ID, `install` waited 3 seconds, said that another nyaawn is running and how to stop it, and exited with 1. The installed copy was as before. After that process was gone, `install` worked. Before this, `install` said that the app is running, while the new app had exited at once because of the lock.
- **The notice "Background Items Added"** (2026-12-20, macOS 15). macOS showed it after every `install` of a new build, 10 seconds later. The system log shows when: macOS reads a launch agent again when its file is written, and posts the notice when the executable has another signature by then. Stopping and starting the agent, writing the same file again, and replacing the executable did not post it, each alone. So `install` writes the file only when it would say something else, and three installs of executables that differ posted nothing. The first install still shows the notice once, as it should. An upgrade shows it once too, at the next login (2026-12-21): macOS checks each launch agent at login, the log says `plist or executable is modified` for nyaawn, and the notice follows 11 seconds later. An ad-hoc signature names one exact build, so macOS takes the next build for another program. In the same log, the agent of an app with a developer's signature was `updated … with same LWCR` and got no notice, so such a signature would probably avoid it. That was not tried. Not seen either: a login with no upgrade before it, which should post nothing.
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

### Stop hooks of a project

The owner saw a cat under a check mark while its session still ran the checks of its project, in a Stop hook that takes 80 seconds and tells Claude to go on when a check fails.
These were checked on 2026-12-20 with scratch sessions that had a second Stop hook, with a hook that logged every event, and with `nyaawn watch`.

- **Stop hooks run at the same time, as children of the Claude Code process.** The record said done at once, while the second hook ran for 6 more seconds.
- **No event arrives when a Stop hook tells Claude to go on.** The next events were `MessageDisplay` and `Stop`, when Claude had answered again. `UserPromptSubmit` did not arrive.
- **A slow hook that sends Claude back.** With a hook that took 6 seconds and returned `"decision": "block"` once, the cat showed working from the prompt on, through both runs of the hook. It showed done 23 seconds after the first `Stop`, which was 10 seconds after the second run of the hook had ended.
- **A short hook.** With a hook that took 1 second, the cat showed done 1 second after `Stop`.
- **`idle_prompt` arrived 10 seconds after the last Stop hook had ended,** in three runs out of three.

One case is not covered, and [issue 11](https://github.com/ma-chisuke/nyaawn/issues/11) holds it: a hook sends Claude back, and Claude then thinks for more than 10 seconds before its next tool call.

## Open work

Open questions, things that are not yet verified, known faults, and the next steps are [issues on GitHub](https://github.com/ma-chisuke/nyaawn/issues), not lists on this page.
What is found, tried, or decided for an issue goes into a comment on that issue. This page changes when the way the app works changes.

Real sessions are connected, and the app is installed on the owner's Mac (2026-12-20).
The owner's `~/.claude/settings.json` has the hooks, and they run the installed copy.
