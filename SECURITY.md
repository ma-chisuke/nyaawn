# Security

[日本語](SECURITY.ja.md)

## Report a vulnerability

Report a vulnerability in private. Do not open an issue for it: issues are public.

Use the [form for a private report](https://github.com/ma-chisuke/nyaawn/security/advisories/new). The Security tab of the repository leads to the same form, under "Report a vulnerability". Only the maintainer sees what you send.

Say in the report:

- the version (`nyaawn --version`), and whether you installed it with Homebrew, with the install script, or from source
- what an attacker can do, and what the attacker needs for it
- the steps that show it

One person maintains nyaawn in spare time, so an answer can take some days. A fix comes out as a new release. After that, the report is published as a security advisory, with your name if you want it there.

The Homebrew tap, `ma-chisuke/homebrew-nyaawn`, has the same form. A report about the formula is welcome in either place.

## Supported versions

Only the latest release gets fixes.

## What nyaawn touches

This helps to judge what a fault can lead to.

- Claude Code runs `nyaawn hook` on its hook events. The hook reads the event from stdin and writes one file for the session under `~/Library/Application Support/nyaawn/sessions/`. The file holds the ID of the session, its working directory, its state, the name of the last event, some times, and a process ID. It holds no prompt and no response.
- The app reads those files and draws the cats. It does not use the network.
- A click on a cat runs `tmux`, `herdr`, or `osascript` to bring the terminal of the session to the front.
- `nyaawn install` copies the executable to `~/Library/Application Support/nyaawn/bin/`, and adds a launch agent that starts it at each login. It changes `~/.claude/settings.json` only after you agree, or when you pass `--hooks`.
- `scripts/install.sh` downloads the latest release from GitHub, checks its SHA-256 hash, and runs `nyaawn install` from it.
