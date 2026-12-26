#!/bin/sh
# Writes data/schemas/schemastore.txt.gz from SchemaStore's catalog as it is today: only patterns and addresses.
#
#   tools/schemas.sh
#
# Each update adds about 32 KB to the history of the repository. Needs: curl, gzip.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
curl -sSf --max-time 120 -o "$work/catalog.json" https://www.schemastore.org/api/json/catalog.json
"$here/../bin/luajit" "$here/schemas.lua" "$work/catalog.json" "$(date -u +%Y-%m-%d)" > "$work/list"
# -n: the same list always gives the same bytes.
gzip -9nc "$work/list" > "$here/../data/schemas/schemastore.txt.gz"
