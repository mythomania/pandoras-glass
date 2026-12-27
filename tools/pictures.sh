#!/bin/sh
# Builds the library that writes WebP, AVIF and GIF (tools/write.c with libwebp, libavif and libaom), and puts it into the user's data
# folder, named by its SHA-256. It's built in a small Alpine Linux of its own, as native.sh wants it, so the same bytes come out on
# every computer. tools/films.sh does the same for FFmpeg.
#
#   tools/pictures.sh
#
# Needs: x86_64 Linux, curl, tar with gzip, and bubblewrap (bwrap); 700 MB of room until it's done, and about 170 MB of downloads.
# JOBS: how many programs run at once; by default, half as many as there are processors.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
. "$here/sources.sh"

# Where the one that is needed stands, in a line like that of lua/film/libraries.lua: x86_64 = { sha256 = "...", size = ... }
known=$here/../lua/picture/libraries.lua

say() { echo "pictures.sh: $*" >&2; }
[ "$(uname -s)-$(uname -m)" = Linux-x86_64 ] || { say "this can only be built on x86_64 Linux so far"; exit 1; }
for each in curl tar gzip bwrap; do
	command -v "$each" >/dev/null || { say "$each isn't installed. (bwrap is in the package bubblewrap.)"; exit 1; }
done
sum=$(sed -n 's/.*x86_64 = { sha256 = "\([0-9a-f]*\)".*/\1/p' "$known" 2>/dev/null || true)
[ "${#sum}" = 64 ] || { say "${known#"$here/../"} doesn't say which one is needed"; exit 1; }

folder=${XDG_DATA_HOME:-$HOME/.local/share}/everything/libraries
if [ -e "$folder/$sum.so" ] && [ "$(sha256sum "$folder/$sum.so" | cut -d" " -f1)" = "$sum" ]; then
	say "it's there already: $folder/$sum.so"
	exit 0
fi
jobs=${JOBS:-$((($(getconf _NPROCESSORS_ONLN) + 1) / 2))}
mkdir -p "$folder"
# In the same folder, so that it's put in place in one step.
work=$(mktemp -d "$folder/build.XXXXXX")
trap 'rm -rf "$work"' EXIT
trap 'exit 1' HUP INT TERM
mkdir "$work/root" "$work/out" "$work/tmp"
tar -xzf "$(download alpine "$work")" -C "$work/root"

inside() {
	nice bwrap --bind "$work/root" / --dev /dev --proc /proc --bind "$work/tmp" /tmp --bind "$work/out" /out --ro-bind "$here/.." /everything \
		--ro-bind "$(readlink -f /etc/resolv.conf)" /etc/resolv.conf --unshare-user --uid 0 --gid 0 --unshare-pid --unshare-ipc --die-with-parent \
		--clearenv --setenv PATH /usr/sbin:/usr/bin:/sbin:/bin --setenv HOME /tmp --setenv JOBS "$jobs" --chdir /tmp "$@"
}
say "getting what it's built with"
# Everything belongs to the one user that there is in here.
inside apk add --quiet --no-cache --no-chown build-base curl cmake nasm perl
say "building it with $jobs programs at once, which takes a few minutes"
if ! inside sh /everything/tools/native.sh /out linux-x86_64 write >"$work/log" 2>&1; then
	tail -n 20 "$work/log" >&2
	say "it couldn't be built. These are the last lines of what was said."
	exit 1
fi
built=$(sha256sum "$work/out/libwrite.so" | cut -d" " -f1)
if [ "$built" != "$sum" ]; then
	say "what came out isn't the same as expected, so it isn't used: $built, and not $sum. Alpine's compiler may have changed."
	exit 1
fi
mv "$work/out/libwrite.so" "$folder/$sum.so"
say "done: pictures can be saved as WebP, AVIF and GIF now"
