-- What was done to things (things.history), and that they need no history.
local histories = require("things.history")
local songs_of = require("example.songs")

local function eq(got, want, what)
	--: is(what, Optional(String))
	if got ~= want then error((what or "") .. ": expected " .. tostring(want) .. ", got " .. tostring(got), 2) end
end

local T = {}

function T.a_thing_works_without_one()
	local songs = songs_of.new(songs_of.invented(5), nil)
	songs:rename("s1", "Other") songs:delete({ "s2" })
	eq(#songs:ids(), 4) eq(songs:says(), nil) eq(#songs:undo(false), 0)
	local again = songs_of.new(songs_of.invented(5), nil)
	again:restore(songs:out())
	local song = again:get("s1")
	eq(song and song.title, "Other") eq(again:get("s2"), nil)
end

function T.throwing_it_away_changes_nothing_else()
	local history = histories.new(nil, nil)
	local songs = songs_of.new(songs_of.invented(5), history)
	songs:rename("s1", "Other")
	history:forget()
	eq(songs:says(), nil) eq(history.bytes, 0)
	local song = songs:get("s1")
	eq(song and song.title, "Other")
end

-- Within its limit, whatever is done; the oldest go first, and the last can always be taken back.
function T.a_limit()
	local history = histories.new(20000, nil)
	local songs = songs_of.new(songs_of.invented(2000), history)
	for i = 1, 1000 do
		songs:rename("s1", "Title " .. i)
		assert(history.bytes <= 20000, "it takes " .. history.bytes)
	end
	assert(#history.done > 15, "steps kept: " .. #history.done)
	local steps = #history.done
	for _ = 1, steps do songs:undo(false) end
	local song = songs:get("s1")
	eq(song and song.title, "Title " .. 1000 - steps)
	songs:delete(songs:ids())
	assert(history.bytes > 20000) eq(#history.done, 1)
	eq(#songs:undo(false), 2000) eq(#songs:ids(), 2000)
end

return T
