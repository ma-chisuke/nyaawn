import Foundation

let usage = """
usage: nyaawn [command]

  (none)            start the app (a cat appears for each Claude Code session)
  install           copy this executable to Application Support, start it, and start it at each login;
                    it asks before it adds the hooks (--hooks: add them, --no-hooks: do not)
  uninstall         stop the app, and remove the copy and the login item;
                    it asks before it removes the hooks (--hooks: remove them, --no-hooks: do not)
  hook              called by Claude Code hooks; reads the hook JSON from stdin
  hooks             print the hooks that connect Claude Code
  hooks add [file]  add them to the settings file of Claude Code (~/.claude/settings.json), changing nothing else
  hooks remove [file]
                    remove them again
  focus <session> [--here]
                    bring the terminal of a session to the front, as a click on its cat does
  watch             print each session's state as it changes: in its record, and as its cat shows it
  demo              show cats with fake sessions for about a minute (start the app first)
  sheet <out.png>   draw all coats and poses into an image
  snapshot <out.png> draw how the strip at the bottom of the screen looks
  film <out.png>    draw one cat frame by frame, as its session goes through every state
  gif <out.gif>     draw the strip in motion, with fake sessions that go through every state
  --version         print the version
"""

let args = CommandLine.arguments
// For install and uninstall: whether to change the settings file of Claude Code too. Without a flag, they ask.
let hooksFlag: Bool? = args.contains("--hooks") ? true : args.contains("--no-hooks") ? false : nil
switch args.count > 1 ? args[1] : "run" {
case "run": runApp()
case "hook": runHook()
case "install": runInstall(hooks: hooksFlag)
case "uninstall": runUninstall(hooks: hooksFlag)
case "hooks": runHooks(Array(args.dropFirst(2)))
case "watch": runWatch()
case "demo": runDemo()
case "focus":
    guard args.count > 2 else { print(usage); exit(1) }
    runFocus(args[2], here: args.dropFirst(3).contains("--here"))
case "sheet": makeSheet(args.count > 2 ? args[2] : "sheet.png")
case "snapshot": makeSnapshot(args.count > 2 ? args[2] : "snapshot.png")
case "film": makeFilm(args.count > 2 ? args[2] : "film.png")
case "gif": makeGIF(args.count > 2 ? args[2] : "demo.gif")
case "-v", "--version", "version": print("nyaawn \(version)")
case "-h", "--help", "help": print(usage)
default:
    print(usage)
    exit(1)
}
