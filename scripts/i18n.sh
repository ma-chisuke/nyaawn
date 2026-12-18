#!/bin/sh
# Checks that each Japanese translation (foo.ja.md) matches the English file it translates (foo.md).
# The last line of a translation records the SHA-256 hash of its English file:
#   <!-- i18n-source: foo.md sha256:<hash> -->
# `scripts/i18n.sh stamp` rewrites that line. Run it only after the Japanese text is up to date.
set -eu
cd "$(dirname "$0")/.."
mode=${1:-check}
status=0

docs() {
  find . -name '*.md' -not -path './.build/*' -not -path './.git/*' -not -path './.claude/*' \
    -not -path './out/*' -not -name 'CLAUDE.md' | sed 's|^\./||' | sort
}

for f in $(docs); do
  case "$f" in
    *.ja.md)
      en=${f%.ja.md}.md
      if [ ! -f "$en" ]; then
        echo "$f: no English file ($en)"; status=1; continue
      fi
      want="<!-- i18n-source: $(basename "$en") sha256:$(shasum -a 256 "$en" | cut -d' ' -f1) -->"
      if [ "$mode" = stamp ]; then
        tmp=$(mktemp)
        grep -v '^<!-- i18n-source: ' "$f" |
          awk '{ l[NR] = $0 } END { n = NR; while (n > 0 && l[n] == "") n--; for (i = 1; i <= n; i++) print l[i] }' > "$tmp"
        printf '\n%s\n' "$want" >> "$tmp"
        mv "$tmp" "$f"
      elif [ "$(tail -n 1 "$f")" != "$want" ]; then
        echo "$f: out of date with $en (update the translation, then run scripts/i18n.sh stamp)"; status=1
      fi
      ;;
    *)
      ja=${f%.md}.ja.md
      if [ ! -f "$ja" ]; then
        echo "$f: no Japanese translation ($ja)"; status=1
      fi
      ;;
  esac
done
exit $status
