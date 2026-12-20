import Foundation

let usage = """
usage: nyaawn [command]

  (none)            start the app (a cat appears for each Claude Code session)
  install           copy this build to Application Support, start it, and start it at each login
  uninstall         stop the app, and remove the copy and the login item
  hook              called by Claude Code hooks; reads the hook JSON from stdin
  hooks             print the hooks settings to add to ~/.claude/settings.json
  focus <session> [--here]
                    bring the terminal of a session to the front, as a click on its cat does
  watch             print each session's state as it changes: in its record, and as its cat shows it
  demo              show cats with fake sessions for about a minute (start the app first)
  sheet <out.png>   draw all coats and poses into an image
  snapshot <out.png> draw how the strip at the bottom of the screen looks
  film <out.png>    draw one cat frame by frame, as its session goes through every state
"""

let args = CommandLine.arguments
switch args.count > 1 ? args[1] : "run" {
case "run": runApp()
case "hook": runHook()
case "install": runInstall()
case "uninstall": runUninstall()
case "hooks": printHooks()
case "watch": runWatch()
case "demo": runDemo()
case "focus":
    guard args.count > 2 else { print(usage); exit(1) }
    runFocus(args[2], here: args.dropFirst(3).contains("--here"))
case "sheet": makeSheet(args.count > 2 ? args[2] : "sheet.png")
case "snapshot": makeSnapshot(args.count > 2 ? args[2] : "snapshot.png")
case "film": makeFilm(args.count > 2 ? args[2] : "film.png")
case "-h", "--help", "help": print(usage)
default:
    print(usage)
    exit(1)
}
