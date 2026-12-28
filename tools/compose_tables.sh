#!/bin/sh
# Writes data/x11-locale/ (see tools/compose_tables.lua) from the libX11
# release pinned in tools/sources.txt.
#
#   tools/compose_tables.sh [out-dir]
#
# Needs: curl, tar with xz.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
. "$here/sources.sh"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
src=$(fetch libx11 "$work")
if [ $# -gt 0 ]; then mkdir -p "$1"; fi
"$here/../bin/luajit" "$here/compose_tables.lua" "$src" "$@"
