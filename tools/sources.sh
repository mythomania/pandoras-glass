# Sourced by the scripts here, which set $here to this directory.

# fetch <name> <dir>: downloads the pinned source for <name>, checks its
# sha256, unpacks it into <dir> and prints the directory it unpacked to.
fetch() {
	line=$(grep -E "^$1[[:space:]]" "$here/sources.txt")
	dest=$2
	set -- $line
	name=$1 version=$2 sum=$3 url=$4
	file="$dest/${url##*/}"
	curl -fsSL -o "$file" "$url"
	actual=$(sha256sum "$file" | cut -d" " -f1)
	if [ "$actual" != "$sum" ]; then
		echo "$name $version checksum mismatch: $actual" >&2
		exit 1
	fi
	top=$(tar -tf "$file" | head -n 1)
	tar -xf "$file" -C "$dest"
	echo "$dest/${top%%/*}"
}
