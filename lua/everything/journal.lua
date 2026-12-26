-- Saves the program's state so that it can be restored however the program ends: the open windows in one small file, and each edited text in its own append-only file.
--
--   journal.new(disk, log) -> journal
--     disk: the files in one directory. read(name) -> bytes or nil. replace(name, bytes) -> whether it worked, and why not. It's atomic
--       begin(name) -> writer, or nil and why: creates the file or empties it. writer.add(text) -> whether it worked, and why not; writer.close(). remove(name). list() -> all names
--       part(name, from, count) -> bytes, or nil if they can't be read: where it's missing, the long texts that only undo needs stay in memory
--   journal:load() -> the saved state as JSON, or nil
--   journal:keep(state): saves it. A JSON object
--   journal:begin(of, name, state) -> number, or nil and why: starts the file of a text. state: as text.edit's on:state() has it. of: the thing. name: the field in it
--     Also returns go_on for a long text, of which only the beginning is written at first. go_on() writes the next part -> whether it worked, why not, and whether that was all. Until then, nothing can be added and the text can't be read
--   journal:add(number, step) -> whether it worked, and why not: appends an edit
--   journal:text(number) -> Written, or nil: the text with all edits applied. journal:forget(number): deletes the file
--   journal:others(known) -> the texts that aren't in `known`, for example because the program ended right after creating one
local edits = require("text.edit")
local json = require("web.json")
local pieces = require("text.pieces")
local kept_json = require("ui.kept_json")
local values = require("web.values")

local M = {}

--: local Json = json.Json
--: Writer = { add = Function({ String }, { Boolean, Optional(String) }), close = Function({}, {}) }
--: Disk = { read = Function({ String }, { Optional(String) }), replace = Function({ String, String }, { Boolean, Optional(String) }), begin = Function({ String }, { Optional(Writer), Optional(String) }), remove = Function({ String }, {}), part = Optional(Function({ String, Number, Number }, { Optional(String) })), list = Function({}, { List(String) }) }
-- "new": a new undo step. "more": replaces the last step, which it extends. "undo" and "redo": of the last step.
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
-- How much of a text is written at once: takes about 2 ms. Of more than 128 KB, as in text.pieces.
local PART = 262144

-- A file of a text: a line that says how it began, then a line for each step. What is too long for JSON follows its line as it is, and then a "\n", without which the program ended while it was
-- written: in the first the text itself, of "bytes", and everywhere the texts that only undo needs, together of "held".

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
	local self = setmetatable({ disk = disk, log = log, name = "open.json", before = "", last = last, writers = {}, sizes = {}, is_failing = false }, Journal)
	-- sizes: how long each file is that is written to, as long as that is known.
	--: is(self.writers, Map(Number, Writer)); is(self.sizes, Map(Number, Number)); is(self.before, String); is(self.name, String); is(self.last, Number); is(self.is_failing, Boolean)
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
	-- Don't overwrite it, as its content may still be needed.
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
	-- Only log the first failure.
	elseif not self.is_failing then self.log("Can't save the session: " .. (why or "")) end
	self.is_failing = not ok
end
--: is_function(Journal.keep, { Journal, Json }, {})

-- Edited texts ---------------------------------------------------------------------------------------

local function sum(held)
	--: is(held, List(edits.Held))
	local bytes = 0
	for _, one in ipairs(held) do bytes = bytes + one.bytes end
	return bytes
end
--: is_function(sum, { List(edits.Held) }, { Number })
-- What reads the text at `at` of the file, or nil where files can't be read in parts.
local function reads(self, number, at)
	--: is(self, Journal); is(number, Number); is(at, Number)
	local part = self.disk.part
	if not part then return nil end
	return function(from, to)
		local text = part(PREFIX .. number, at + from, to - from)
		return text and #text == to - from and text or nil
	end
end
--: is_function(reads, { Journal, Number, Number }, { Optional(Function({ Number, Number }, { Optional(String) })) })
-- These are in the file now, one after another from `at` on, so memory doesn't need them any more.
local function let_go(self, number, held, at)
	--: is(self, Journal); is(number, Number); is(held, List(edits.Held)); is(at, Number)
	for _, one in ipairs(held) do
		local read = reads(self, number, at)
		if read then one.between = read end
		at = at + one.bytes
	end
end
--: is_function(let_go, { Journal, Number, List(edits.Held), Number }, {})

function Journal:begin(of, name, state)
	--: is(of, String); is(name, String); is(state, edits.State)
	local number = self.last + 1
	-- A long text comes after the rest, as it is: as JSON, reading it would make many times its size of small strings.
	local content = state.content
	local held = {} --: is(held, List(edits.Held))
	local done, undone = kept_json.write_edits(state.done, held), kept_json.write_edits(state.undone, held)
	local is_long = content.bytes > PART or #held > 0
	local text = attempt(function()
		return json.write_any(object({ of = of, name = name, text = not is_long and pieces.whole(content) or nil, bytes = is_long and content.bytes or nil, held = #held > 0 and sum(held) or nil, anchor = state.anchor, caret = state.caret, affinity = state.affinity, done = done, undone = undone })) .. "\n"
	end)
	if not text then return nil, "it can't be written as JSON" end
	local writer, why = self.disk.begin(PREFIX .. number)
	if not writer then return nil, why end
	local ok, trouble = writer.add(text)
	if not ok then
		writer.close()
		self.disk.remove(PREFIX .. number)
		return nil, trouble
	end
	self.last, self.writers[number] = number, writer
	self.sizes[number] = #text + (is_long and content.bytes + sum(held) + 1 or 0)
	if not is_long then return number, nil end
	-- index: which of the texts it's at, 0: the text itself.
	local at, index = 0, 0
	return number, nil, function()
		local own = held[index]
		local size = own and own.bytes or content.bytes
		local last = math.min(size, at + PART)
		local part = nil --: is(part, Optional(String))
		if own then part = own.between(at, last) else part = pieces.between(content, at, last) end
		if not part then return false, "what undo needs can't be read", false end
		local is_added, why_not = writer.add(part)
		at = last
		if at == size then at, index = 0, index + 1 end
		local is_last = index > #held
		if is_added and is_last then
			is_added, why_not = writer.add("\n")
			if is_added then let_go(self, number, held, #text + content.bytes) end
		end
		return is_added, why_not, is_last
	end
end
--: is_function(Journal.begin, { Journal, String, String, edits.State }, { Optional(Number), Optional(String), Optional(GoOn) })

function Journal:add(number, step)
	--: is(number, Number); is(step, Step)
	local writer = self.writers[number]
	if not writer then return false, "the journal file isn't open" end
	local fields = { is = step.is } --: is(fields, Map(String, Json))
	local held = {} --: is(held, List(edits.Held))
	if step.is == "new" then fields.edit = kept_json.write_edits({ step.edit }, held)
	elseif step.is == "more" then fields.edit = kept_json.write_edits({ step.edit }, held)
	else fields.edit = nil end
	local line = attempt(function() return json.write_any(object(fields)) .. "\n" end)
	if not line then return false, "it can't be written as JSON" end
	local size = self.sizes[number]
	-- Until all of it is written: afterwards nobody knows how much of it is there.
	self.sizes[number] = nil
	local ok, why = writer.add(line)
	for _, one in ipairs(held) do
		local text = one.between(0, one.bytes)
		if not text then return false, "what undo needs can't be read" end
		if ok then ok, why = writer.add(text) end
	end
	if ok and #held > 0 then ok, why = writer.add("\n") end
	if ok and size then
		let_go(self, number, held, size + #line)
		self.sizes[number] = size + #line + (#held > 0 and sum(held) + 1 or 0)
	end
	return ok, why
end
--: is_function(Journal.add, { Journal, Number, Step }, { Boolean, Optional(String) })

-- take: as kept_json.read_edits has it.
--: Take = Function({ Number }, { edits.Held })
local function read_step(line, take)
	--: is(line, String); is(take, Take)
	local f = values.fields(json.read_any(line))
	local kind = values.text(f.is)
	if kind == "undo" then return { is = "undo" } elseif kind == "redo" then return { is = "redo" } end
	local edit = kept_json.read_edits(f.edit, take)[1]
	if not edit then error("no edit", 0) end
	if kind == "more" then return { is = "more", edit = edit } end
	return { is = "new", edit = edit }
end
--: is_function(read_step, { String, Take }, { Step })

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

-- The first line, and where what follows it begins; nil if the program ended before it and the long text after it were written.
local function first_line(all)
	--: is(all, String)
	local ends = all:find("\n", 1, true)
	if not ends then return "", nil end
	local first = all:sub(1, ends - 1)
	-- Only that of a long text says so.
	local bytes = first:match('"bytes":(%d+)')
	if bytes then
		local f = values.fields(attempt(function() return json.read_any(first) end))
		if f.bytes then
			local at = ends + 1 + values.number(f.bytes) + (f.held and values.number(f.held) or 0)
			if all:sub(at, at) ~= "\n" then return first, nil end
		end
	end
	return first, ends + 1
end
--: is_function(first_line, { String }, { String, Optional(Number) })

function Journal:text(number)
	--: is(number, Number)
	local all = self.disk.read(PREFIX .. number)
	if not all then return nil end
	local first, from = first_line(all)
	-- The program ended while the text was written.
	if not from then return nil end
	return (attempt(function()
		local f = values.fields(json.read_any(first or ""))
		local bytes = f.bytes and values.number(f.bytes)
		local text = bytes and all:sub(from, from + bytes - 1) or values.text(f.text)
		-- Where the next line begins, or the next long text behind one.
		local at = bytes and from + bytes or from
		local function take(count)
			--: is(count, Number)
			local begins = at - 1
			at = at + count
			return { bytes = count, between = reads(self, number, begins) or function(from, to) return all:sub(begins + from + 1, begins + to) end }
		end
		--: is(take, Take)
		local done, undone = kept_json.read_edits(f.done, take), kept_json.read_edits(f.undone, take)
		if bytes then at = at + 1 end
		local on = edits.new({ multiline = true, now_ms = function() return 0 end, saved = { text = text, anchor = values.number(f.anchor), caret = values.number(f.caret), affinity = values.text(f.affinity), done = done, undone = undone } })
		-- The last line is incomplete if the program ended while writing it. Stop at the first invalid line, because later edits apply to a text that includes it.
		while true do
			local ends = all:find("\n", at, true)
			if not ends then break end
			local line = all:sub(at, ends - 1)
			at = ends + 1
			if not attempt(function()
				local step = read_step(line, take)
				if at > ends + 1 then
					if all:sub(at, at) ~= "\n" then error("it isn't all there", 0) end
					at = at + 1
				end
				do_again(on, step)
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
	self.writers[number], self.sizes[number] = nil, nil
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
			else
				local _, at = first_line(self.disk.read(name) or "\n")
				if not at then self.disk.remove(name) end
			end
		end
	end
	return out
end
--: is_function(Journal.others, { Journal, Set(Number) }, { List(Other) })

M.Journal = Journal

return M
