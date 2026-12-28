#!/bin/sh
# What of bin/ and native/ is built from which pins, for .github/workflows/build-vendored.yml.
#
# tools/sources.txt is the pin: the version, address and SHA-256 of each download, checked when it's fetched
# (tools/sources.sh). tools/vendored.txt is the record: for each unit that is in the repository, the pin it was built
# from, what built it, and the SHA-256 of each of its files. A unit is one library or LuaJIT for one target.
#
#   tools/vendored.sh list                           every unit: "<target> <unit>"
#   tools/vendored.sh pin <target> <unit>            its pin as it is in this tree
#   tools/vendored.sh stale                          the units whose pin isn't the recorded one, as list prints them
#   tools/vendored.sh matrix                         those as JSON for a workflow, each with the runner that builds it
#   tools/vendored.sh verify                         fails if a recorded file isn't there with its recorded SHA-256
#   tools/vendored.sh build <target> <unit> <out>    builds it into <out> as it lies in the repository. Needs docker and curl
#   tools/vendored.sh place <dir> <by>               copies what build made (<dir>/<unit>-<target>/...) into the tree and records it
#   tools/vendored.sh record <target> <unit> <by>    records the unit as it is in this tree
#
# A unit's pin is a SHA-256 over: the lines of tools/sources.txt it is built from, the line of the Alpine Linux it is
# built in, and the files of this repository that go into it (ours in C, patches, headers). The scripts that build
# (tools/native.sh, tools/luajit.sh, this one) are not in it, so that a change to one of them doesn't make every binary
# anew: to build a unit again without a change of its pin, delete its lines from tools/vendored.txt.
#
# <by> says what made the files: "by-hand" for what was in the repository before there was a record, and
# "run-<id>.<attempt>@<commit>" for a run of the workflow.
#
# A build runs in the Alpine Linux that tools/sources.txt pins, as tools/films.sh and tools/pictures.sh do it, on a
# computer of the target's processor: nothing is cross-compiled but what is for Windows (MinGW-w64) and LuaJIT for glibc
# (clang against Debian 8's packages). The packages that apk adds there aren't pinned beyond Alpine's version; the build
# prints which ones it had.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/.." && pwd)
record=$here/vendored.txt
. "$here/sources.sh"

UNITS="linux-x86_64 luajit
linux-x86_64 zlib
linux-x86_64 harfbuzz
linux-x86_64 box3d
linux-x86_64 ffmpeg
linux-x86_64 ffmpeg_small
linux-x86_64 rows
linux-x86_64 sqlite
linux-x86_64 tls
linux-x86_64 colors
linux-x86_64 languages
linux-aarch64 luajit
linux-aarch64 zlib
linux-aarch64 harfbuzz
linux-aarch64 box3d
linux-aarch64 ffmpeg
linux-aarch64 rows
linux-aarch64 sqlite
linux-aarch64 tls
linux-aarch64 colors
linux-gnu-x86_64 luajit
linux-gnu-aarch64 luajit
windows-x86_64 luajit
windows-x86_64 win
windows-x86_64 shut
windows-x86_64 harfbuzz
windows-x86_64 ffmpeg
windows-x86_64 rows
windows-x86_64 sqlite
windows-x86_64 tls
windows-x86_64 colors"

fail() {
	echo "vendored.sh: $*" >&2
	exit 1
}

# describe <target> <unit>: sets
#   sources   the names in tools/sources.txt it is built from
#   files     the files and folders of the repository that go into it
#   outputs   the files and folders it consists of
#   packages  what apk adds to build it
#   alpine    the name in tools/sources.txt of the Alpine Linux it is built in
describe() {
	echo "$UNITS" | grep -qx "$1 $2" || fail "no unit $2 for $1"
	sources='' files='' packages="build-base curl"
	case "$1" in
		*-aarch64) alpine=alpine-aarch64 ;;
		*) alpine=alpine ;;
	esac
	case "$1" in windows-*) packages="$packages mingw-w64-gcc" ;; esac
	if [ "$2" = luajit ]; then
		sources=luajit
		case "$1" in
			linux-x86_64) outputs="bin/luajit-bin bin/ld-musl-x86_64.so.1" ;;
			linux-aarch64) outputs="bin/luajit-aarch64-bin bin/ld-musl-aarch64.so.1" ;;
			linux-gnu-*)
				arch=${1#linux-gnu-}
				sources="luajit libc6-$arch libc6-dev-$arch libgcc-dev-$arch linux-libc-dev-$arch"
				packages="$packages clang lld llvm"
				[ "$arch" = x86_64 ] && outputs=bin/luajit-gnu-bin || outputs=bin/luajit-gnu-$arch-bin
				;;
			windows-x86_64)
				files="tools/windows/everything.c tools/windows/everything.ico tools/windows/luajit.manifest"
				outputs="bin/luajit.exe bin/everything.exe"
				;;
		esac
		return
	fi
	case "$1" in
		windows-*) outputs=native/$1/$2.dll ;;
		*) outputs=native/$1/lib$2.so ;;
	esac
	case "$2" in
		zlib)
			sources=zlib
			outputs=native/$1/libz.so
			;;
		harfbuzz | box3d | sqlite) sources=$2 ;;
		ffmpeg | ffmpeg_small)
			sources="zlib dav1d ffmpeg"
			files="tools/ffmpeg.patch tools/comb.c data/c/ffmpeg/comb.h"
			packages="$packages meson nasm patch pkgconf"
			;;
		rows)
			sources=sqlite
			files="tools/rows.c data/c/rows"
			;;
		tls)
			sources=mbedtls
			files="tools/tls.c tools/tls_config.h data/c/tls"
			;;
		colors)
			case "$1" in
				windows-*)
					sources="tree-sitter musl"
					files="tools/colors.c data/c/colors"
					;;
				*)
					# data/c/linux: the kernel's headers, which Alpine's compiler doesn't bring
					sources="tree-sitter zlib"
					files="tools/colors.c data/c/colors data/c/linux"
					;;
			esac
			;;
		languages)
			sources="$(sed -n 's/^\(arborium-[^ ]*\) .*/\1/p' "$here/sources.txt") tree-sitter-rust tree-sitter-markdown jinja2-parser jinja2-scanner"
			outputs=native/$1/languages
			;;
		win) files="tools/win data/c/win" ;;
		shut) files="tools/shut.c data/c/shut" ;;
	esac
}

# pin <target> <unit>: prints the unit's pin
pin() {
	describe "$1" "$2"
	for name in $alpine $sources; do
		grep -qE "^$name[[:space:]]" "$here/sources.txt" || fail "tools/sources.txt has no $name"
	done
	{
		for name in $alpine $sources; do
			line=$(grep -E "^$name[[:space:]]" "$here/sources.txt")
			# shellcheck disable=SC2086
			echo source $line
		done
		# Only what git has, so that nothing that happens to lie in the folder counts.
		# shellcheck disable=SC2086
		[ -z "$files" ] || (cd "$root" && git ls-files -- $files | LC_ALL=C sort | while read -r file; do
			echo "file $(sha256sum "$file" | cut -d" " -f1) $file"
		done)
	} | sha256sum | cut -d" " -f1
}

# recorded <target> <unit>: prints the pin that the record has for it, or nothing
recorded() {
	[ ! -f "$record" ] || sed -n "s/^unit $1 $2 \([0-9a-f]*\) .*/\1/p" "$record"
}

# stale: prints the units to build, and says of each unit on standard error whether it is one
stale() {
	echo "$UNITS" | while read -r target unit; do
		pinned=$(pin "$target" "$unit")
		vendored=$(recorded "$target" "$unit")
		if [ "$pinned" = "$vendored" ]; then
			echo "Skipping $unit for $target: its pin ($pinned) is already vendored" >&2
		else
			echo "Building $unit for $target: its pin ($pinned) isn't the vendored one (${vendored:-none})" >&2
			echo "$target $unit"
		fi
	done
}

# files_of <outputs...>: prints the files that git has or would take of them, sorted
files_of() {
	(cd "$root" && git ls-files --cached --others --exclude-standard -- "$@" | LC_ALL=C sort -u)
}

# record_unit <target> <unit> <by>
record_unit() {
	pinned=$(pin "$1" "$2")
	describe "$1" "$2"
	# shellcheck disable=SC2086
	found=$(files_of $outputs)
	for output in $outputs; do
		echo "$found" | grep -q "^$output\(/\|\$\)" || fail "$2 for $1 has no $output"
	done
	new=$(mktemp)
	{
		echo "# What of bin/ and native/ was built from which pin, by what: tools/vendored.sh writes and explains it."
		{
			[ ! -f "$record" ] || grep -v -e "^#" -e "^unit $1 $2 " -e "^file $1 $2 " "$record" || true
			echo "unit $1 $2 $pinned $3"
			echo "$found" | while read -r file; do
				echo "file $1 $2 $(sha256sum "$root/$file" | cut -d" " -f1) $file"
			done
		} | LC_ALL=C sort -k2,2 -k3,3 -k1,1r -k5,5
	} >"$new"
	cat "$new" >"$record"
	rm "$new"
}

command=${1:-}
[ $# -eq 0 ] || shift
case "$command" in
	list) echo "$UNITS" ;;
	pin)
		[ $# -eq 2 ] || fail "pin <target> <unit>"
		pin "$1" "$2"
		;;
	stale) stale ;;
	matrix)
		# Each on a computer of its target's processor.
		units=$(stale)
		echo "$units" | {
			printf '['
			comma=''
			while read -r target unit; do
				[ -n "$target" ] || continue
				case "$target" in
					*-aarch64) os=ubuntu-24.04-arm ;;
					*) os=ubuntu-latest ;;
				esac
				printf '%s{"target":"%s","unit":"%s","os":"%s"}' "$comma" "$target" "$unit" "$os"
				comma=,
			done
			printf ']\n'
		}
		;;
	verify)
		[ -f "$record" ] || { echo "nothing is recorded: there is no tools/vendored.txt"; exit 0; }
		result=0
		grep "^file " "$record" | {
			while read -r _ target unit sum file; do
				if [ ! -f "$root/$file" ]; then
					echo "FAIL $file ($unit for $target) is recorded but isn't there" >&2
					result=1
				elif [ "$(sha256sum "$root/$file" | cut -d" " -f1)" != "$sum" ]; then
					echo "FAIL $file ($unit for $target) isn't the file that was recorded: somebody changed it without tools/vendored.sh" >&2
					result=1
				fi
			done
			exit "$result"
		} || result=1
		[ "$result" -ne 0 ] || echo "OK: $(grep -c "^file " "$record") files are the recorded ones"
		exit "$result"
		;;
	build)
		[ $# -eq 3 ] || fail "build <target> <unit> <out>"
		describe "$1" "$2"
		case "$alpine-$(uname -m)" in
			alpine-x86_64 | alpine-aarch64-aarch64 | alpine-aarch64-arm64) ;;
			*) fail "$2 for $1 is built on a computer of that processor, not on $(uname -m)" ;;
		esac
		mkdir -p "$3"
		out=$(cd "$3" && pwd)
		work=$(mktemp -d)
		trap 'rm -rf "$work"' EXIT
		image=everything-build-$alpine
		rootfs=$(download "$alpine" "$work")
		docker import "$rootfs" "$image" >/dev/null
		# The repository can't be written from in there. JOBS: see tools/native.sh.
		docker run --rm -v "$root:/everything:ro" -v "$out:/out" -e JOBS \
			"$image" sh /everything/tools/vendored.sh inside "$1" "$2"
		for output in $outputs; do
			[ -e "$out/$output" ] || fail "the build of $2 for $1 made no $output"
		done
		;;
	# What build runs in the Alpine Linux: /everything is the repository, /out is for what is made.
	inside)
		describe "$1" "$2"
		# shellcheck disable=SC2086
		apk add --quiet --no-cache $packages
		echo "Built with:"
		apk info -v | LC_ALL=C sort
		if [ "$2" = luajit ]; then
			sh /everything/tools/luajit.sh /out/bin "$1"
		else
			sh /everything/tools/native.sh "/out/native/$1" "$1" "$2"
		fi
		# For whoever takes it from here, who isn't root.
		chmod -R a+rX /out
		;;
	place)
		[ $# -eq 2 ] || fail "place <dir> <by>"
		[ -d "$1" ] || fail "there is no $1"
		from=$(cd "$1" && pwd)
		for dir in "$from"/*/; do
			[ -d "$dir" ] || continue
			name=$(basename "$dir")
			unit=${name%%-*} target=${name#*-}
			describe "$target" "$unit"
			(cd "$dir" && find . -type f | sed 's|^\./||') | while read -r file; do
				# What carries a file between jobs drops whether it can be run: as git has it, and if git doesn't have it yet, like the others.
				mode=$(cd "$root" && git ls-files -s -- "$file" | cut -c4-6)
				if [ -z "$mode" ]; then
					case "$file" in
						*.gz | *.txt) mode=644 ;;
						*) mode=755 ;;
					esac
				fi
				mkdir -p "$(dirname "$root/$file")"
				cp "$dir/$file" "$root/$file"
				chmod "$mode" "$root/$file"
			done
			record_unit "$target" "$unit" "$2"
			echo "placed $unit for $target"
		done
		;;
	record)
		[ $# -eq 3 ] || fail "record <target> <unit> <by>"
		record_unit "$1" "$2" "$3"
		;;
	*)
		sed -n '2,/^set -eu/p' "$0" | sed '$d; s/^# \{0,1\}//' >&2
		exit 1
		;;
esac
