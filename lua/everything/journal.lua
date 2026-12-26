-- What the program is to have again after a new start, however it ended: which things are open and how, in one small file, and apart from it what was written in things, each in a file of its own that only
-- grows by what was done.
--
--   journal.new(disk, log) -> journal
--     disk: of one directory, by the names in it: read(name) -> bytes or nil. replace(name, bytes) -> whether it could, and why not: there is always the old one or the new one.
--       begin(name) -> writer, or nil and why: a new file, whatever was there; writer.add(text) -> whether it could, and why not; writer.close(). remove(name). list() -> all names
--   journal:load() -> what was kept, as JSON; nil: nothing
--   journal:keep(state): this from now on, as JSON with an object outside
--   journal:begin(of, name, saved) -> number, or nil and why: writes down a text that is typed in: of which thing, and in which field of it
--     And go_on, for a long one, of which only the beginning is written yet: go_on() writes the next part -> whether it could, and why not, and whether that was all. Nothing can be added before, and until then it's no text
--   journal:add(number, step) -> whether it could, and why not: what was done to that text then
--   journal:text(number) -> Written, or nil: a text with all that was done to it since. journal:forget(number): nobody needs it any more
--   journal:others(known) -> the texts that aren't among the known, such as when the program ended just after it had begun one
local edits = require("text.edit")
local json = require("web.json")
local kept_json = require("ui.kept_json")
local values = require("web.values")

local M = {}

--: local Json = json.Json
--: Writer = { add = Function({ String }, { Boolean, Optional(String) }), close = Function({}, {}) }
--: Disk = { read = Function({ String }, { Optional(String) }), replace = Function({ String, String }, { Boolean, Optional(String) }), begin = Function({ String }, { Optional(Writer), Optional(String) }), remove = Function({ String }, {}), list = Function({}, { List(String) }) }
-- "new": it was done after the ones before it. "more": it takes the place of the last one, which it goes on from. The last one is taken back, or done again.
--: New = { is = "new", edit = edits.Edit }
--: More = { is = "more", edit = edits.Edit }
--: Undo = { is = "undo" }
--: Redo = { is = "redo" }
--: Step = OneOf(New, More, Undo, Redo)
--: Written = { of = String, name = String, saved = edits.Saved }
--: Other = { of = String, name = String, number = Number }

-- One writes the next part of a long text.
--: GoOn = Function({}, { Boolean, Optional(String), Boolean })

local PREFIX = "written."
-- How much of a text is written at once: takes about a millisecond.
local PART = 131072

local Journal = {}
Journal.__index = Journal

local function number_of(name)
	--: is(name, String)
	return name:sub(1, #PREFIX) == PREFIX and tonumber(name:sub(#PREFIX + 1)) or nil
end
--: is_function(number_of, { String }, { Optional(Number) })

function M.new(disk, log)
	--: is(disk, Disk)
	--: is(log, Function({ String }, {}))
	local last = 0
	for _, name in ipairs(disk.list()) do last = math.max(last, number_of(name) or 0) end
	local self = setmetatable({ disk = disk, log = log, name = "open.json", before = "", last = last, writers = {}, is_failing = false }, Journal)
	--: is(self.writers, Map(Number, Writer)); is(self.before, String); is(self.name, String); is(self.last, Number); is(self.is_failing, Boolean)
	return self
end

local function object(fields)
	--: is(fields, Map(String, Json))
	return { is = "object", fields = fields }
end
--: is_function(object, { Map(String, Json) }, { Json })

function Journal:load()
	local text = self.disk.read(self.name)
	if not text then return nil end
	local state = json.read_any(text)
	if type(state) == "table" and state.is == "object" then return state end
	-- It isn't written over, as somebody may want what is in it.
	local new = "open.new.json"
	if self.name ~= new and self.disk.read(new) then
		self.name = new
		return self:load()
	end
	self.log("Can't read the saved session. It stays in " .. self.name .. ", and the new session is saved in " .. new .. ".")
	self.name = new
	return nil
end
--: is_function(Journal.load, { Journal }, { Optional(Json) })

function Journal:keep(state)
	--: is(state, Json)
	local new, wrong = attempt(function() return json.write_any(state) end)
	if new and new == self.before then return end
	local ok, why = false, wrong --: is(ok, Boolean); is(why, Optional(String))
	if new then ok, why = self.disk.replace(self.name, new) end
	if ok and new then self.before = new
	-- Once, and not each time.
	elseif not self.is_failing then self.log("Can't save the session: " .. (why or "")) end
	self.is_failing = not ok
end
--: is_function(Journal.keep, { Journal, Json }, {})

-- What was written in things ---------------------------------------------------------------------------

function Journal:begin(of, name, saved)
	--: is(of, String); is(name, String); is(saved, edits.Saved)
	local number = self.last + 1
	-- A long text comes before the rest, in parts.
	local long = #saved.text > PART and saved.text or nil
	local text = attempt(function()
		return json.write_any(object({ of = of, name = name, text = not long and saved.text or nil, anchor = saved.anchor, caret = saved.caret, affinity = saved.affinity, done = kept_json.write_edits(saved.done), undone = kept_json.write_edits(saved.undone) })) .. "\n"
	end)
	if not text then return nil, "it can't be written as JSON" end
	local writer, why = self.disk.begin(PREFIX .. number)
	if not writer then return nil, why end
	local ok, trouble = writer.add(long and '{"text":"' or text)
	if not ok then
		writer.close()
		self.disk.remove(PREFIX .. number)
		return nil, trouble
	end
	self.last, self.writers[number] = number, writer
	if not long then return number, nil end
	local at, rest = 1, text
	return number, nil, function()
		local last = math.min(#long, at + PART - 1)
		-- Not within a character.
		for _ = 1, 3 do
			local next_byte = long:byte(last + 1) or 0
			if next_byte >= 128 and next_byte < 192 then last = last - 1 end
		end
		local is_last = last == #long
		local is_added, why_not = writer.add(json.any_text(long:sub(at, last)):sub(2, is_last and -1 or -2) .. (is_last and "," .. rest:sub(2) or ""))
		at = last + 1
		return is_added, why_not, is_last
	end
end
--: is_function(Journal.begin, { Journal, String, String, edits.Saved }, { Optional(Number), Optional(String), Optional(GoOn) })

function Journal:add(number, step)
	--: is(number, Number); is(step, Step)
	local writer = self.writers[number]
	if not writer then return false, "the journal file isn't open" end
	local fields = { is = step.is } --: is(fields, Map(String, Json))
	if step.is == "new" then fields.edit = kept_json.write_edits({ step.edit })
	elseif step.is == "more" then fields.edit = kept_json.write_edits({ step.edit })
	else fields.edit = nil end
	local line = attempt(function() return json.write_any(object(fields)) .. "\n" end)
	if not line then return false, "it can't be written as JSON" end
	return writer.add(line)
end
--: is_function(Journal.add, { Journal, Number, Step }, { Boolean, Optional(String) })

local function read_step(line)
	--: is(line, String)
	local f = values.fields(json.read_any(line))
	local kind = values.text(f.is)
	if kind == "undo" then return { is = "undo" } elseif kind == "redo" then return { is = "redo" } end
	local edit = kept_json.read_edits(f.edit)[1]
	if not edit then error("no edit", 0) end
	if kind == "more" then return { is = "more", edit = edit } end
	return { is = "new", edit = edit }
end
--: is_function(read_step, { String }, { Step })

local function do_again(on, step)
	--: is(on, edits.Text); is(step, Step)
	if step.is == "new" then on:again(step.edit)
	elseif step.is == "more" then
		on:undo()
		on:again(step.edit)
	elseif step.is == "undo" then on:undo()
	else on:redo() end
end
--: is_function(do_again, { edits.Text, Step }, {})

function Journal:text(number)
	--: is(number, Number)
	local all = self.disk.read(PREFIX .. number)
	if not all then return nil end
	local first, at = all:match("^([^\n]*)\n()")
	return (attempt(function()
		local f = values.fields(json.read_any(first or ""))
		local on = edits.new({ multiline = true, now_ms = function() return 0 end, saved = { text = values.text(f.text), anchor = values.number(f.anchor), caret = values.number(f.caret), affinity = values.text(f.affinity), done = kept_json.read_edits(f.done), undone = kept_json.read_edits(f.undone) } })
		-- The last line isn't whole if the program ended in the middle of it. What comes after one that can't be read was done to another text than this.
		for line in all:sub(tonumber(at) or 1):gmatch("([^\n]*)\n") do
			if not attempt(function()
				do_again(on, read_step(line))
				return true
			end) then break end
		end
		local saved = on:out()
		if not saved then error("nothing", 0) end
		local out = { of = values.text(f.of), name = values.text(f.name), saved = saved } --: is(out, Written)
		return out
	end))
end
--: is_function(Journal.text, { Journal, Number }, { Optional(Written) })

function Journal:forget(number)
	--: is(number, Number)
	local writer = self.writers[number]
	if writer then writer.close() end
	self.writers[number] = nil
	self.disk.remove(PREFIX .. number)
end

function Journal:others(known)
	--: is(known, Set(Number))
	local out = {} --: is(out, List(Other))
	for _, name in ipairs(self.disk.list()) do
		local number = number_of(name)
		if number and not known[number] then
			local one = self:text(number)
			if one then out[#out + 1] = { of = one.of, name = one.name, number = number }
			-- The program ended while it was begun, and what it was to replace is still there.
			elseif not (self.disk.read(name) or "\n"):find("\n", 1, true) then self.disk.remove(name) end
		end
	end
	return out
end
--: is_function(Journal.others, { Journal, Set(Number) }, { List(Other) })

M.Journal = Journal

return M
