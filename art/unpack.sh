#!/bin/bash
# art/unpack.sh: the game's fonts and UI icons the scripts read, into art/work/game/ (git-ignored:
# they are the game's files). Run it again after a game update.
set -eu

cd "$(dirname "$0")"

PACKS="$HOME/.local/share/Steam/steamapps/common/Project Spark/Packs"

mkdir -p work && cd work && rm -rf game
python3 ../fpk.py "$PACKS/UI.fpk" extract game IconsRemaster/Sections/ IconsRemaster/IPButtons/ \
  IconsRemaster/Notifications/
python3 ../fpk.py "$PACKS/Fonts.fpk" extract game libel-suit-

find game -type f | wc -l
