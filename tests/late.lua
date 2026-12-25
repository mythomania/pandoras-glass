-- What is handed out, as if it were on another computer: what is asked and changed gets there later, and the answer comes later still.
-- Readings are answered at once, as in a window.
--
-- late(songs) -> { songs, turn() -> whether anything was there to do, waiting() -> how many things haven't got their answer }
local handed_out = require("example.song_handed")

--: Late = { songs = handed_out.Songs, turn = Function({}, { Boolean }), waiting = Function({}, { Number }) }
return function(songs)
	--: is(songs, handed_out.Songs)
	local way = {}
	--: is(way, List(Function({}, {})))
	local function later(work)
		--: is(work, Function({}, {}))
		way[#way + 1] = work
	end
	local handed = {
		count = songs.count, part = songs.part, where = songs.where, get = songs.get, says = songs.says,
		step = function(text, from, by, f)
			later(function() songs.step(text, from, by, function(found) later(function() f(found) end) end) end)
		end,
		between = function(text, a, b, f)
			later(function() songs.between(text, a, b, function(ids) later(function() f(ids) end) end) end)
		end,
		all = function(text, f)
			later(function() songs.all(text, function(ids) later(function() f(ids) end) end) end)
		end,
		next = function(text, begins, from, after, f)
			later(function() songs.next(text, begins, from, after, function(found) later(function() f(found) end) end) end)
		end,
		among = function(text, ids, f)
			later(function() songs.among(text, ids, function(there) later(function() f(there) end) end) end)
		end,
		took = function(place, text, f)
			later(function() songs.took(place, text, function(took) later(function() f(took) end) end) end)
		end,
		rename = function(place, id, title, ended)
			later(function() songs.rename(place, id, title, function(how) later(function() ended(how) end) end) end)
		end,
		delete = function(place, text, ids, ended)
			later(function() songs.delete(place, text, ids, function(how) later(function() ended(how) end) end) end)
		end,
		undo = function(place, redo, ended)
			later(function() songs.undo(place, redo, function(how) later(function() ended(how) end) end) end)
		end,
	}
	--: is(handed, handed_out.Songs)
	local all = { songs = handed, turn = function()
		local work = table.remove(way, 1)
		if work then work() end
		return work ~= nil
	end, waiting = function() return #way end }
	--: is(all, Late)
	return all
end
