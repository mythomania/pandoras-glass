-- What was typed and isn't saved, written down as it goes (everything.written, everything.journal).
local fields = require("ui.field")
local journals = require("everything.journal")
local writtens = require("everything.written")
local support = ...
local eq = support.eq
local T = {}

local function disk()
	local files = {}
	return files, { read = function(name) return files[name] end, replace = function(name, bytes) files[name] = bytes return true end, begin = function(name)
		files[name] = ""
		return { add = function(text) files[name] = files[name] .. text return true end, close = function() end }
	end, remove = function(name) files[name] = nil end, list = function()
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
	eq(again.text == "c" .. LONG, true)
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
	eq(after.texts("thing").text.text == "first" .. LONG, true)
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

return T
