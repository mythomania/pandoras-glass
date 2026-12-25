-- What was done to things (things.history), and that they need no history: with the songs that are only in memory.
local histories = require("things.history")
local songs_of = require("example.songs")

local function eq(got, want, what)
	--: is(what, Optional(String))
	if got ~= want then error((what or "") .. ": expected " .. tostring(want) .. ", got " .. tostring(got), 2) end
end

local T = {}

function T.a_thing_works_without_one()
	local songs = songs_of.new(songs_of.invented(5))
	songs:rename("s1", "Other") songs:delete({ "s2" })
	local song = songs:get("s1")
	eq(#songs:ids(), 4) eq(song and song.title, "Other") eq(songs:get("s2"), nil)
end

function T.throwing_it_away_changes_nothing_else()
	local history = histories.new(nil, nil)
	local songs = songs_of.new(songs_of.invented(5))
	songs:rename("s1", "Other", history)
	history:forget()
	eq(history:says(), nil) eq(history.bytes, 0)
	local song = songs:get("s1")
	eq(song and song.title, "Other")
end

-- Within its limit, whatever is done; the oldest go first, and the last can always be taken back.
function T.a_limit()
	local history = histories.new(20000, nil)
	local songs = songs_of.new(songs_of.invented(2000))
	for i = 1, 1000 do
		songs:rename("s1", "Title " .. i, history)
		assert(history.bytes <= 20000, "it takes " .. history.bytes)
	end
	assert(#history.done > 15, "steps kept: " .. #history.done)
	local steps = #history.done
	for _ = 1, steps do songs:undo(history, false) end
	local song = songs:get("s1")
	eq(song and song.title, "Title " .. 1000 - steps)
	songs:delete(songs:ids(), history)
	assert(history.bytes > 20000) eq(#history.done, 1)
	local undone = songs:undo(history, false)
	eq(undone and undone.some.many and undone.some.many.count, 2000) eq(#songs:ids(), 2000)
end

-- Two who change the same songs, each with a history of their own.
function T.only_what_was_done_here_is_taken_back()
	local mine, theirs = histories.new(nil, nil), histories.new(nil, nil)
	local songs = songs_of.new(songs_of.invented(5))
	local function title(id)
		--: is(id, String)
		local song = songs:get(id)
		return song and song.title
	end
	songs:rename("s1", "Mine", mine) songs:rename("s2", "Theirs", theirs)
	local undone, why = songs:undo(mine, false)
	eq(undone and undone.first, "s1") eq(title("s2"), "Theirs") assert(title("s1") ~= "Mine")
	undone, why = songs:undo(mine, false)
	eq(undone, nil) eq(why, "There is nothing to take back.")
	-- The other one has changed it since: that stays, and the step is gone, so that the one before can be taken back.
	songs:rename("s3", "First", mine) songs:rename("s1", "Mine", mine) songs:rename("s1", "Theirs", theirs)
	undone, why = songs:undo(mine, false)
	eq(undone, nil) eq(why and why:sub(1, 29), "This has been changed since: ") eq(title("s1"), "Theirs")
	undone = songs:undo(mine, false)
	eq(undone and undone.first, "s3") eq(undone and undone.left, nil) eq(#mine.undone, 1)
	-- Of several, those that nobody else has changed.
	songs:delete({ "s1", "s2", "s3" }, mine)
	songs:undo(mine, false) songs:delete({ "s2" }, theirs)
	undone = songs:undo(mine, true)
	eq(undone and #undone.some.keys, 2) eq(undone and undone.left, "one of these has been changed since and stays as it is") eq(#songs:ids(), 2)
	undone = songs:undo(mine, false)
	eq(undone and #undone.some.keys, 2) eq(undone and undone.left, nil) eq(title("s2"), nil) eq(#songs:ids(), 4)
	-- A title can't be given back to a song that is gone.
	songs:rename("s4", "Mine", mine) songs:delete({ "s4" }, theirs)
	undone, why = songs:undo(mine, false)
	eq(undone, nil)
	local bytes = histories.new(nil, mine:out()).bytes
	eq(mine.bytes, bytes, "what it takes")
end

return T
