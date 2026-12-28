-- What was typed and isn't saved, written down as it goes (everything.written, everything.journal).
local fields = require("ui.field")
local journals = require("everything.journal")
local pieces = require("text.pieces")
local writtens = require("everything.written")
local support = ...
local eq = support.eq
local T = {}

local function disk()
	local files = {}
	return files, { read = function(name) return files[name] end, replace = function(name, bytes, done)
		files[name] = bytes
		done(true)
	end, begin = function(name)
		files[name] = ""
		return { add = function(text) files[name] = files[name] .. text end, settled = function(done) done(true) end, close = function() end }
	end, remove = function(name) files[name] = nil end, part = function(name, from, count) return files[name] and files[name]:sub(from + 1, from + count) end, list = function()
		local out = {}
		for name in pairs(files) do out[#out + 1] = name end
		return out
	end }
end
-- wakes: what waits for its time, which only comes when somebody says so.
local function started(on_disk, saved)
	local wakes = {}
	return writtens.new({ journal = journals.new(on_disk, error), saved = saved, unix_time = function() return 0 end, now_ms = function() return 0 end, wake = function(f, at) wakes[f] = at end, changed = function() end, trouble = error }), wakes
end
local function typed_in(written, text)
	local field = fields.new({ text = text, multiline = true, now_ms = function() return 0 end })
	field.on.heard = function(how, edit) written.heard("thing", "text", how, edit, field) end
	field.on:select(0, 0)
	return field
end
local function count(files)
	local n = 0
	for _ in pairs(files) do n = n + 1 end
	return n
end

local LONG = ('"Größe"\t\\ 世界\n'):rep(30000)

function T.a_long_text_is_written_in_parts()
	local files, on_disk = disk()
	local written = started(on_disk, nil)
	local field = typed_in(written, LONG)
	field.on:type("a") field.on:type("b")
	field.on:undo()
	field.on:paste("c")
	assert(#files["written.1"] < #LONG / 2, "only its beginning so far")
	written.settle()
	local again = started(on_disk, written.out()).texts("thing").text
	eq(pieces.whole(again.content) == "c" .. LONG, true)
	eq(#again.done, 1)
end

function T.a_crash_leaves_the_one_before()
	local files, on_disk = disk()
	local written = started(on_disk, nil)
	typed_in(written, LONG).on:type("first")
	written.settle()
	written.closed("thing", { is = "null" }, true, true)
	-- Another one begins, and the program ends in the middle of it.
	typed_in(written, "second" .. LONG).on:type("x")
	eq(count(files), 2)
	local after = started(on_disk, written.out())
	eq(count(files), 1)
	eq(pieces.whole(after.texts("thing").text.content) == "first" .. LONG, true)
end

function T.places_far_from_each_other_are_changed_apart()
	local lines = {}
	for i = 1, 3000 do lines[i] = "line " .. i .. "\n" end
	local before = table.concat(lines)
	lines[2], lines[2900] = "other\n", "another one\n"
	local after = table.concat(lines)
	local field = fields.new({ text = before, multiline = true, now_ms = function() return 0 end })
	local at = before:find("line 1500", 1, true) - 1
	field.on:select(at, at)
	field:replace_with(after)
	eq(field:text() == after, true)
	eq(#field.on.done[1].parts, 2)
	eq(after:sub(field.on.caret + 1, field.on.caret + 9), "line 1500")
	field:step(false)
	eq(field:text() == before, true)
end

-- A long text that only undo needs is in the file and not in memory, wherever the file goes on to.
function T.what_undo_needs_is_read_from_the_file()
	local files, on_disk = disk()
	local written = started(on_disk, nil)
	local field = typed_in(written, "ab" .. LONG .. "yz")
	field.on:select(1, 2 + #LONG)
	field.on:paste("-")
	field.on:type("é")
	local held = field.on.done[1].parts[1].removed_held
	local in_memory = held.between
	written.settle()
	assert(held.between ~= in_memory)
	eq(held.bytes, #LONG + 1)
	eq(field:text(), "a-éyz")
	field.on:undo() field.on:undo()
	eq(field:text() == "ab" .. LONG .. "yz", true)
	field.on:redo() field.on:redo()
	written.settle()
	-- The program ends in the middle of the next long one.
	field.on:select_all()
	field.on:paste(LONG)
	written.settle()
	local whole = files["written.1"]
	for _, left in ipairs({ 1, 2, #LONG }) do
		files["written.1"] = whole:sub(1, -left)
		local again = started(on_disk, written.out()).texts("thing").text
		eq(pieces.whole(again.content) == (left == 1 and LONG or "a-éyz"), true)
	end
	files["written.1"] = whole
	-- After each start it's begun anew with the next edit, and the file before is gone.
	local out = written.out()
	for round = 1, 3 do
		local next_one = started(on_disk, out)
		local on = fields.new({ multiline = true, now_ms = function() return 0 end }, next_one.texts("thing").text)
		on.on.heard = function(how, edit) next_one.heard("thing", "text", how, edit, on) end
		on.on:type("" .. round)
		next_one.settle()
		out = next_one.out()
		eq(count(files), 1)
		while #on.on.done > 0 do on.on:undo() end
		eq(on:text() == "ab" .. LONG .. "yz", true)
		while #on.on.undone > 0 do on.on:redo() end
		eq(on:text() == LONG .. ("123"):sub(1, round), true)
		next_one.settle()
	end
	-- Only the last 500 steps are kept.
	local last = started(on_disk, out)
	local on = fields.new({ multiline = true, now_ms = function() return 0 end }, last.texts("thing").text)
	on.on.heard = function(how, edit) last.heard("thing", "text", how, edit, on) end
	for i = 1, 501 do on.on:paste("x") end
	last.settle()
	local after = started(on_disk, last.out()).texts("thing").text
	eq(#after.done, 500)
	eq(pieces.whole(after.content) == LONG .. "123" .. ("x"):rep(501), true)
	-- Without the file nothing can be undone past it, and nothing breaks.
	field.on.heard = nil
	local stuck = {}
	field.on.stuck = function(is_forth) stuck[#stuck + 1] = is_forth end
	eq(field:step(false), true)
	eq(files["written.1"], nil)
	while field.on.done[1] do
		local before = #field.on.done
		field.on:undo()
		if #field.on.done == before then break end
	end
	eq(#field.on.done, 1)
	eq(field:text(), "a-yz")
	eq(#stuck, 1) eq(stuck[1], false)
	eq(field:step(false), false)
end

return T
