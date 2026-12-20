#!/bin/sh
# Installs the latest release of nyaawn, for people without Homebrew:
#   curl -fsSL https://raw.githubusercontent.com/ma-chisuke/nyaawn/main/scripts/install.sh | sh
# It downloads the executable, checks its SHA-256 hash, and runs `nyaawn install` from it. That command copies the
# executable to ~/Library/Application Support/nyaawn/bin/nyaawn, starts the app, starts it at each login,
# and asks before it changes the settings of Claude Code. Run the script again to upgrade.
# NYAAWN_RELEASE_URL names another place that holds the two files, such as one release:
#   https://github.com/ma-chisuke/nyaawn/releases/download/v0.1.0
set -eu

die() {
  echo "nyaawn: $1" >&2
  exit 1
}

# All the work is in a function, so that a script that arrived only in part does nothing.
main() {
  base=${NYAAWN_RELEASE_URL:-https://github.com/ma-chisuke/nyaawn/releases/latest/download}
  [ "$(uname -s)" = Darwin ] || die "it runs on macOS only"
  [ "$(sw_vers -productVersion | cut -d. -f1)" -ge 13 ] || die "it needs macOS 13 or later"

  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  echo "Downloading nyaawn from $base"
  for f in nyaawn-macos.tar.gz nyaawn-macos.tar.gz.sha256; do
    curl -fsSL "$base/$f" -o "$tmp/$f" || die "cannot download $base/$f"
  done
  (cd "$tmp" && shasum -a 256 -c nyaawn-macos.tar.gz.sha256 >/dev/null 2>&1) || die "the download does not have the hash that the release names"
  tar -xzf "$tmp/nyaawn-macos.tar.gz" -C "$tmp"

  # With `curl | sh` the script itself is on stdin. Give `nyaawn install` the terminal, so that it can ask.
  if [ -t 1 ] && (: < /dev/tty) 2>/dev/null; then
    "$tmp/nyaawn" install < /dev/tty
  else
    "$tmp/nyaawn" install
  fi
  echo
  echo "nyaawn is not on your PATH. Run the installed copy by its path, for example to remove everything again:"
  echo "  '$HOME/Library/Application Support/nyaawn/bin/nyaawn' uninstall"
}

main "$@"
