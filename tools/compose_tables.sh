#!/bin/sh
# Writes data/x11-locale/ (see tools/compose_tables.py) from the libX11
# release pinned in tools/sources.txt.
#
#   tools/compose_tables.sh [out-dir]
#
# Needs: curl, python3, a C preprocessor as cpp.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
. "$here/sources.sh"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
src=$(fetch libx11 "$work")
python3 "$here/compose_tables.py" "$src" "$@"
