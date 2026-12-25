-- Whether tests/apart keeps what the tests start away from the person's folders, screen and sound. There is a pretended person here,
-- with folders and variables of their own, and nothing may be written there.
local support = ...

local T = {}

local function eq(got, want, what)
	if got ~= want then error((what or "") .. ": expected " .. tostring(want) .. ", got " .. tostring(got), 2) end
end

-- A shell script that the pretended person runs, with $1 and so on. root: the repository, dir: the test's own directory.
local PERSON = [[
root=$1 dir=$2
shift 2
unset TESTS_APART
person=$dir/person
mkdir -p "$person/home" "$person/state" "$person/config" "$person/cache" "$person/data" "$person/run" "$dir/own"
chmod 700 "$person/run"
export HOME="$person/home" XDG_STATE_HOME="$person/state" XDG_CONFIG_HOME="$person/config" XDG_CACHE_HOME="$person/cache" \
	XDG_DATA_HOME="$person/data" XDG_RUNTIME_DIR="$person/run" WAYLAND_DISPLAY=wayland-of-the-person DISPLAY=:97 \
	PULSE_SERVER="unix:$person/run/sound" DBUS_SESSION_BUS_ADDRESS="unix:path=$person/run/bus" root dir
]]
-- -> whether it went well, what it said, and what is in the person's folders then.
local function as_person(script, ...)
	local directory = support.directory()
	local ok, said = support.run(90, "sh", "-c", PERSON .. script, "sh", support.root, directory.path, ...)
	local _, written = support.run(10, "sh", "-c", 'cd "$1/person" && find . -mindepth 2 | LC_ALL=C sort | head -n 20', "sh", directory.path)
	directory.remove()
	return ok, said, written
end

-- Starts the songs without saying where they are kept, stops them once they have printed the link, and says which files of songs
-- there are in tests/apart's folders.
local SONGS = [[
mkfifo "$dir/own/said"
"$root/bin/luajit" "$root/examples/run.lua" songs browser > "$dir/own/said" 2>&1 & program=$!
while read -r line; do
	case $line in http://*) echo "a link"; kill -TERM $program ;; esac
done < "$dir/own/said"
wait $program || true
[ -z "${TESTS_APART:-}" ] || (cd "$TESTS_APART" && find . -type f -path "*song*")
]]

function T.the_folders_and_variables_are_others()
	local ok, said, written = as_person([[
		"$root/tests/apart" sh -c 'for name in HOME XDG_STATE_HOME XDG_CONFIG_HOME XDG_CACHE_HOME XDG_DATA_HOME XDG_RUNTIME_DIR; do
			eval "path=\$$name"
			case $path in "$TESTS_APART"/*) [ -w "$path" ] || echo "$name cannot be written" ;; *) echo "$name is $path" ;; esac
		done
		env | grep "=.*$1\|of-the-person\|^DISPLAY" | grep -v "^dir=" || echo nothing of theirs' sh "$dir/person"]])
	eq(ok, true, said) eq(said, "nothing of theirs") eq(written, "")
end

function T.all_that_starts_tests_goes_through_it()
	-- This runs in tests/run.lua, however that was started.
	local ok, said = support.run(10, "sh", "-c", 'test -n "$TESTS_APART" && test "$HOME" = "$TESTS_APART/home"')
	eq(ok, true, "tests/run.lua didn't: " .. said)
	-- And it does so when a person starts it. No test has this name.
	local _, fresh, written = as_person([["$root/bin/luajit" "$root/tests/run.lua" "apart: none of these"]])
	eq(fresh, "0 passed, 0 failed") eq(written, "")
	local _, without = support.run(20, "sh", "-c", [[cd "$1" && for file in tests/all tests/looks/all tests/bind/all check/javascript/tests/all; do
		grep -q '|| exec .*/apart"\{0,1\} ' "$file" || echo "$file"
	done]], "sh", support.root)
	eq(without, "", "these don't go through it")
end

function T.the_songs_keep_nothing_with_the_person()
	local ok, said, written = as_person([["$root/tests/apart" sh -c "$1"]], SONGS)
	eq(ok, true, said) eq(written, "")
	-- The store, and what SQLite has beside it.
	local first, rest = said:match("^([^\n]*)\n(.*)$")
	eq(first, "a link") eq(((rest or ""):gsub("%./state/everything/stores/songs[%w-]*\n?", "")), "")
	-- And this would notice it: without tests/apart, that is with the person.
	local _, _, theirs = as_person(SONGS)
	eq(theirs:find("./state/everything/stores/songs", 1, true) ~= nil, true, "nothing was found: " .. theirs)
end

for _, kind in ipairs({ "chromium", "firefox" }) do
	T[kind .. "_writes_nothing_to_the_person"] = function()
		local bun = support.program("BUN", "bun")
		if not bun then support.skip("there is no bun, which drives the browsers (BUN says where it is)") end
		local browser = kind == "firefox" and support.program("FIREFOX", "firefox", "firefox-esr")
			or kind == "chromium" and support.program("CHROMIUM", "chromium", "chromium-browser", "google-chrome")
		if not browser then support.skip(("there is no %s in PATH (%s says where it is)"):format(kind, kind:upper())) end
		local ok, said, written = as_person([["$root/tests/apart" "$1" "$root/tests/apart.js" "$2" "$3" "$dir/own"]], bun, kind, browser)
		eq(ok, true, said) eq(written, "")
		ok, said, written = as_person([["$1" "$root/tests/apart.js" "$2" "$3" "$dir/own"]], bun, kind, browser)
		eq(ok, false, "it starts without tests/apart") eq(said:find("tests/apart has to run this", 1, true) ~= nil, true, said) eq(written, "")
	end
end

return T
