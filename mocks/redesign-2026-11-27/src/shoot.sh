#!/bin/zsh
# usage: src/shoot.sh skills-c agents-config ...   (page state names; see out/ after a build)
# Needs a headless screenshot tool: the line below uses the one on the author's machine. Any tool that
# renders out/<name>.html at 1440x900 will do. Copy the PNG you want to keep into screens/.
cd "$(dirname "$0")/.." && node src/build.mjs || exit 1
for v in "$@"; do
  ~/.claude/skills/impeccable/scripts/impeccable shot out/$v.html --viewport 1440x900 --out out/.shot-$v >/dev/null 2>&1
  mv out/.shot-$v/1440x900.png out/$v.png && rm -rf out/.shot-$v && echo "shot $v"
done
