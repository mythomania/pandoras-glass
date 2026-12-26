-- Saves the program's state so that it can be restored however the program ends: the open windows in one small file, and each edited text in its own append-only file.
--
--   journal.new(disk, log) -> journal
--     disk: the files in one directory. Nothing waits for the disk (files.saving), so failures are reported later. read(name) -> bytes or nil. replace(name, bytes, done): atomic. done(ok, why)
--       begin(name, failed) -> writer: creates the file or empties it. failed(why): not all of it could be written. writer: files.saving's Writer. remove(name). list() -> all names
--       part(name, from, count) -> bytes, or nil if they can't be read: where it's missing, the long texts that only undo needs stay in memory
--       is_behind(): much is still to be written, so more should wait; optional
--       freed(): called when much isn't needed in memory any more; optional
--   journal:load() -> the saved state as JSON, or nil
--   journal:keep(state, done): saves it. A JSON object. done(): it's on the disk, or failed, which is logged
--   journal:begin(of, name, state, failed) -> number, or nil and why: starts the file of a text. failed(why): something couldn't be written, and nothing after it is. state: as text.edit's on:state() has it. of: the thing. name: the field in it
--     Also returns go_on for a long text, of which only the beginning is written at first. go_on() adds the next part -> whether that could be read, why not, and whether that was all. Until then, nothing can be added and the text can't be read
--   journal:add(number, step) -> whether it can be written, and why not: appends an edit
--   journal:settled(number, done): done(ok) when everything that was added to this text so far is on the disk, or failed. is_behind(): as above
--   journal:text(number) -> Written, or nil: the text with all edits applied. journal:forget(number): deletes the file
--   journal:others(known) -> the texts that aren't in `known`, for example because the program ended right after creating one
local edits = require("text.edit")
local json = require("web.json")
local pieces = require("text.pieces")
local savings = require("files.saving")
local kept_json = require("ui.kept_json")
local values = require("web.values")

local M = {}

--: local Json = json.Json
--: local Writer = savings.Writer
--: Disk = { read = Function({ String }, { Optional(String) }), is_behind = Optional(Function({}, { Boolean })), replace = Function({ String, String, savings.Done }, {}), begin = Function({ String, Function({ String }, {}) }, { Writer }), remove = Function({ String }, {}), part = Optional(Function({ String, Number, Number }, { Optional(String) })), freed = Optional(Function({}, {})), list = Function({}, { List(String) }) }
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
	-- sizes: how long each file is that is written to, with what isn't on the disk yet.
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

function Journal:keep(state, done)
	--: is(state, Json); is(done, Function({}, {}))
	local new, wrong = attempt(function() return json.write_any(state) end)
	if new and new == self.before then return done() end
	local function told(ok, why)
		--: is(ok, Boolean); is(why, Optional(String))
		if not ok then
			if self.before == new then self.before = "" end
			-- Only log the first failure.
			if not self.is_failing then self.log("Can't save the session: " .. (why or "")) end
		end
		self.is_failing = not ok
		done()
	end
	--: is(told, savings.Done)
	if not new then return told(false, wrong) end
	self.before = new
	self.disk.replace(self.name, new, told)
end
--: is_function(Journal.keep, { Journal, Json, Function({}, {}) }, {})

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
-- These were added to the file, one after another from `at` on. Once they're in it, memory doesn't need them any more.
local function let_go(self, number, held, at)
	--: is(self, Journal); is(number, Number); is(held, List(edits.Held)); is(at, Number)
	if #held == 0 or not self.disk.part then return end
	self:settled(number, function(ok)
		if not ok then return end
		for _, one in ipairs(held) do
			local read = reads(self, number, at)
			if read then one.between = read end
			at = at + one.bytes
		end
		local freed = self.disk.freed
		if freed then freed() end
	end)
end
--: is_function(let_go, { Journal, Number, List(edits.Held), Number }, {})

function Journal:settled(number, done)
	--: is(number, Number); is(done, Function({ Boolean }, {}))
	local writer = self.writers[number]
	if writer then writer.settled(done) else done(false) end
end
--: is_function(Journal.settled, { Journal, Number, Function({ Boolean }, {}) }, {})

function Journal:is_behind()
	local is_behind = self.disk.is_behind
	return is_behind ~= nil and is_behind()
end
--: is_function(Journal.is_behind, { Journal }, { Boolean })

function Journal:begin(of, name, state, failed)
	--: is(of, String); is(name, String); is(state, edits.State); is(failed, Function({ String }, {}))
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
	local writer = self.disk.begin(PREFIX .. number, failed)
	writer.add(text)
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
		writer.add(part)
		at = last
		if at == size then at, index = 0, index + 1 end
		local is_last = index > #held
		if is_last then
			writer.add("\n")
			let_go(self, number, held, #text + content.bytes)
		end
		return true, nil, is_last
	end
end
--: is_function(Journal.begin, { Journal, String, String, edits.State, Function({ String }, {}) }, { Optional(Number), Optional(String), Optional(GoOn) })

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
	local texts = {} --: is(texts, List(String))
	for i, one in ipairs(held) do
		local text = one.between(0, one.bytes)
		if not text then return false, "what undo needs can't be read" end
		texts[i] = text
	end
	writer.add(line)
	for _, text in ipairs(texts) do writer.add(text) end
	if #held > 0 then writer.add("\n") end
	if size then
		let_go(self, number, held, size + #line)
		self.sizes[number] = size + #line + (#held > 0 and sum(held) + 1 or 0)
	end
	return true, nil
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

-- A file, read in parts where that's possible, as it can be some hundred MB.
--   bytes(from, count): fewer at its end. line(from) -> the line that begins there, without its "\n", and where the next one begins; nil if there is no whole one
--: Source = { bytes = Function({ Number, Number }, { String }), line = Function({ Number }, { Optional(String), Number }) }
local function opened(self, number)
	--: is(self, Journal); is(number, Number)
	local name, part = PREFIX .. number, self.disk.part
	local all = nil --: is(all, Optional(String))
	if part then all = part(name, 0, 0) else all = self.disk.read(name) end
	local whole = all
	if not whole then return nil end
	local function bytes(from, count)
		--: is(from, Number); is(count, Number)
		if part then return part(name, from, count) or "" end
		return whole:sub(from + 1, from + count)
	end
	--: is_function(bytes, { Number, Number }, { String })
	return { bytes = bytes, line = function(from)
		local parts, size = {}, 4096 --: is(parts, List(String))
		while true do
			local text = bytes(from, size)
			local ends = text:find("\n", 1, true)
			if ends then
				parts[#parts + 1] = text:sub(1, ends - 1)
				return table.concat(parts), from + ends
			end
			if #text < size then return nil, from end
			parts[#parts + 1], from, size = text, from + size, PART
		end
	end }
end
--: is_function(opened, { Journal, Number }, { Optional(Source) })

-- The first line, and where what follows it begins; nil if the program ended before it and the long text after it were written.
local function first_line(source)
	--: is(source, Source)
	local first, after = source.line(0)
	if not first then return "", nil end
	-- Only that of a long text says so.
	if first:find('"bytes":%d') then
		local f = values.fields(attempt(function() return json.read_any(first) end))
		if f.bytes and source.bytes(after + values.number(f.bytes) + (f.held and values.number(f.held) or 0), 1) ~= "\n" then return first, nil end
	end
	return first, after
end
--: is_function(first_line, { Source }, { String, Optional(Number) })

-- In parts, as reading takes twice the memory of each for a moment.
local READ = 8 * 2 ^ 20
local function long_text(source, from, bytes)
	--: is(source, Source); is(from, Number); is(bytes, Number)
	local all, at = pieces.of(""), 0
	while at < bytes do
		local text = source.bytes(from + at, math.min(READ, bytes - at))
		if text == "" then error("it isn't all there", 0) end
		all, at = pieces.joined(all, pieces.of(text)), at + #text
	end
	return all
end
--: is_function(long_text, { Source, Number, Number }, { pieces.Pieces })

function Journal:text(number)
	--: is(number, Number)
	local source = opened(self, number)
	if not source then return nil end
	local first, from = first_line(source)
	-- The program ended while the text was written.
	if not from then return nil end
	return (attempt(function()
		local f = values.fields(json.read_any(first))
		local bytes = f.bytes and values.number(f.bytes)
		local content = bytes and long_text(source, from, bytes) or pieces.of(values.text(f.text))
		-- Where the next line begins, or the next long text behind one.
		local at = bytes and from + bytes or from
		local function take(count)
			--: is(count, Number)
			local begins = at
			at = at + count
			return { bytes = count, between = reads(self, number, begins) or function(one, other) return source.bytes(begins + one, other - one) end }
		end
		--: is(take, Take)
		local done, undone = kept_json.read_edits(f.done, take), kept_json.read_edits(f.undone, take)
		if bytes then at = at + 1 end
		local on = edits.new({ multiline = true, now_ms = function() return 0 end, saved = { content = content, anchor = values.number(f.anchor), caret = values.number(f.caret), affinity = values.text(f.affinity), done = done, undone = undone } })
		-- The last line is incomplete if the program ended while writing it. Stop at the first invalid line, because later edits apply to a text that includes it.
		while true do
			local line, after = source.line(at)
			if not line then break end
			at = after
			if not attempt(function()
				local step = read_step(line, take)
				if at > after then
					if source.bytes(at, 1) ~= "\n" then error("it isn't all there", 0) end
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
				local source = opened(self, number)
				local _, at = "", 0 --: is(at, Optional(Number))
				if source then _, at = first_line(source) end
				if not at then self.disk.remove(name) end
			end
		end
	end
	return out
end
--: is_function(Journal.others, { Journal, Set(Number) }, { List(Other) })

M.Journal = Journal

return M
