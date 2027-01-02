-- Saves the program's state so that it can be restored however the program ends: the open windows in one small file, and each edited text in its own append-only file.
--
--   journal.new(disk, log) -> journal
--     disk: the files in one directory. Nothing waits for the disk (files.save_queue), so failures are reported later. read(name) -> bytes or nil. replace(name, bytes, done): atomic. done(ok, why)
--       begin(name, failed) -> writer: creates the file or empties it. failed(why): not all of it could be written. writer: files.save_queue's Writer. remove(name). list() -> all names
--       part(name, from, count) -> bytes, or nil if they can't be read: where it's missing, the long texts that only undo needs stay in memory
--       is_behind(): much is still to be written, so more should wait; optional
--       freed(): called when much isn't needed in memory any more; optional
--   journal:load() -> the saved state as JSON, or nil
--   journal:keep(state, done): saves it. A JSON object. done(): it's on the disk, or failed, which is logged
--   journal:begin(of, name, state, failed) -> number, or nil and why: starts the file of a text. failed(why): something couldn't be written, and nothing after it is. state: as text.edit's create_saved_state returns it. of: the thing. name: the field in it
--     Also returns go_on for a long text, of which only the beginning is written at first. go_on() adds the next part -> whether that could be read, why not, and whether that was all. Until then, nothing can be added and the text can't be read
--   journal:add(number, step) -> whether it can be written, and why not: appends an edit
--   journal:settled(number, done): done(ok) when everything that was added to this text so far is on the disk, or failed. is_behind(): as above
--   journal:text(number) -> Written, or nil: the text with all edits applied. journal:forget(number): deletes the file
--   journal:others(known) -> the texts that aren't in `known`, for example because the program ended right after creating one
local edits = require("text.edit")
local json = require("web.json")
local pieces = require("text.piece_tree")
local savings = require("files.save_queue")
local kept_json = require("ui.persistent_state_json")
local values = require("web.json_validation")

local M = {}

--: local Json = json.Json
--: local Writer = savings.FileWriter
local Disk = {} --: is_interface(Disk)
function Disk.read(file_name)
	--: is(file_name, String)
	--: returns(Optional(String))
end
Disk.is_behind = {} --: is_interface_field(Disk.is_behind, Optional(Function({}, { Boolean })))
function Disk.replace(file_name, file_content, on_replaced)
	--: is(file_name, String); is(file_content, String); is(on_replaced, savings.SaveCallback)
	--: returns()
end
function Disk.begin(file_name, on_write_failure)
	--: is(file_name, String); is(on_write_failure, Function({ String }, {}))
	--: returns(Writer)
end
function Disk.remove(file_name)
	--: is(file_name, String)
	--: returns()
end
Disk.part = {} --: is_interface_field(Disk.part, Optional(Function({ String, Number, Number }, { Optional(String) })))
Disk.freed = {} --: is_interface_field(Disk.freed, Optional(Function({}, {})))
function Disk.list()
	--: returns(List(String))
end
-- "new": a new undo step. "more": replaces the last step, which it extends. "undo" and "redo": of the last step.
--: New = { discriminator = "new", edit = edits.Edit }
--: More = { discriminator = "more", edit = edits.Edit }
--: Undo = { discriminator = "undo" }
--: Redo = { discriminator = "redo" }
--: Step = OneOf(New, More, Undo, Redo)
--: Written = { of = String, name = String, saved = edits.SavedTextState }
--: Other = { of = String, name = String, number = Number }

-- One writes the next part of a long text.
--: GoOn = Function({}, { Boolean, Optional(String), Boolean })

local PREFIX = "written."
-- How much of a text is written at once: takes about 2 ms. Of more than 128 KB, as in text.piece_tree.
local PART = 262144

-- A file of a text: a line that says how it began, then a line for each step. What is too long for JSON follows its line as it is, and then a "\n", without which the program ended while it was
-- written: in the first the text itself, of "bytes", and everywhere the texts that only undo needs, together of "held".

local Journal = {}
Journal.__index = Journal

local function number_of(name)
	--: is(name, String)
	--: returns(Optional(Number))
	return name:sub(1, #PREFIX) == PREFIX and tonumber(name:sub(#PREFIX + 1)) or nil
end

function M.new(disk, log)
	--: is(disk, Disk)
	--: is(log, Function({ String }, {}))
	--: returns(Journal)
	local last = 0
	for _, name in ipairs(disk.list()) do last = math.max(last, number_of(name) or 0) end
	local self = setmetatable({ disk = disk, log = log, name = "open.json", before = "", last = last, writers = {}, sizes = {}, is_failing = false }, Journal)
	-- sizes: how long each file is that is written to, with what isn't on the disk yet.
	--: is(self.writers, Map(Number, Writer)); is(self.sizes, Map(Number, Number)); is(self.before, String); is(self.name, String); is(self.last, Number); is(self.is_failing, Boolean)
	return self
end

local function object(fields)
	--: is(fields, Map(String, Json))
	--: returns(Json)
	return { discriminator = "object", fields = fields }
end

function Journal:load()
	--: returns(Optional(Json))
	local text = self.disk.read(self.name)
	if not text then return nil end
	local state = json.parse_surrogateescape(text)
	if type(state) == "table" and state.discriminator == "object" then return state end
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

function Journal:keep(state, done)
	--: is(state, Json); is(done, Function({}, {}))
	--: returns()
	local worked, new_or_why = pcall(function() return json.serialize_surrogateescape(state) end)
	if worked and new_or_why == self.before then return done() end
	local function told(ok, why)
		--: is(ok, Boolean); is(why, Optional(String))
		if not ok then
			if worked and self.before == new_or_why then self.before = "" end
			-- Only log the first failure.
			if not self.is_failing then self.log("Can't save the session: " .. (why or "")) end
		end
		self.is_failing = not ok
		done()
	end
	--: is(told, savings.SaveCallback)
	if not worked then return told(false, new_or_why) end
	self.before = new_or_why
	self.disk.replace(self.name, new_or_why, told)
end

-- Edited texts ---------------------------------------------------------------------------------------

local function sum(held)
	--: is(held, List(edits.TextSource))
	--: returns(Number)
	local bytes = 0
	for _, one in ipairs(held) do bytes = bytes + one.byte_count end
	return bytes
end
-- What reads the text at `at` of the file, or nil where files can't be read in parts.
local function reads(self, number, at)
	--: is(self, Journal); is(number, Number); is(at, Number)
	--: returns(Optional(Function({ Number, Number }, { Optional(String) })))
	local part = self.disk.part
	if not part then return nil end
	return function(from, to)
		local text = part(PREFIX .. number, at + from, to - from)
		return text and #text == to - from and text or nil
	end
end
-- These were added to the file, one after another from `at` on. Once they're in it, memory doesn't need them any more.
local function let_go(self, number, held, at)
	--: is(self, Journal); is(number, Number); is(held, List(edits.TextSource)); is(at, Number)
	--: returns()
	if #held == 0 or not self.disk.part then return end
	self:settled(number, function(ok)
		if not ok then return end
		for _, one in ipairs(held) do
			local read = reads(self, number, at)
			if read then one.read_text_range = read end
			at = at + one.byte_count
		end
		local freed = self.disk.freed
		if freed then freed() end
	end)
end

function Journal:settled(number, done)
	--: is(number, Number); is(done, Function({ Boolean }, {}))
	--: returns()
	local writer = self.writers[number]
	if writer then writer.call_when_written(done) else done(false) end
end

function Journal:is_behind()
	--: returns(Boolean)
	local is_behind = self.disk.is_behind
	return is_behind ~= nil and is_behind()
end

function Journal:begin(of, name, state, failed)
	--: is(of, String); is(name, String); is(state, edits.SavedTextState); is(failed, Function({ String }, {}))
	--: returns(Optional(Number), Optional(String), Optional(GoOn))
	local number = self.last + 1
	-- A long text comes after the rest, as it is: as JSON, reading it would make many times its size of small strings.
	local content = state.content
	local held = {} --: is(held, List(edits.TextSource))
	local done, undone = kept_json.write_edits(state.undo_stack, held), kept_json.write_edits(state.redo_stack, held)
	local is_long = content.byte_count > PART or #held > 0
	local worked, text = pcall(function()
		return json.serialize_surrogateescape(object({ of = of, name = name, text = not is_long and pieces.get_text(content) or nil, bytes = is_long and content.byte_count or nil, held = #held > 0 and sum(held) or nil, anchor = state.anchor, caret = state.caret, affinity = state.affinity, done = done, undone = undone })) .. "\n"
	end)
	if not worked then return nil, "it can't be written as JSON" end
	local writer = self.disk.begin(PREFIX .. number, failed)
	writer.append(text)
	self.last, self.writers[number] = number, writer
	self.sizes[number] = #text + (is_long and content.byte_count + sum(held) + 1 or 0)
	if not is_long then return number, nil end
	-- index: which of the texts it's at, 0: the text itself.
	local at, index = 0, 0
	return number, nil, function()
		local own = held[index]
		local size = own and own.byte_count or content.byte_count
		local last = math.min(size, at + PART)
		local part = nil --: is(part, Optional(String))
		if own then part = own.read_text_range(at, last) else part = pieces.get_text_range(content, at, last) end
		if not part then return false, "what undo needs can't be read", false end
		writer.append(part)
		at = last
		if at == size then at, index = 0, index + 1 end
		local is_last = index > #held
		if is_last then
			writer.append("\n")
			let_go(self, number, held, #text + content.byte_count)
		end
		return true, nil, is_last
	end
end

function Journal:add(number, step)
	--: is(number, Number); is(step, Step)
	--: returns(Boolean, Optional(String))
	local writer = self.writers[number]
	if not writer then return false, "the journal file isn't open" end
	local fields = { is = step.discriminator } --: is(fields, Map(String, Json))
	local held = {} --: is(held, List(edits.TextSource))
	if step.discriminator == "new" then fields.edit = kept_json.write_edits({ step.edit }, held)
	elseif step.discriminator == "more" then fields.edit = kept_json.write_edits({ step.edit }, held)
	else fields.edit = nil end
	local worked, line = pcall(function() return json.serialize_surrogateescape(object(fields)) .. "\n" end)
	if not worked then line = nil end
	if not line then return false, "it can't be written as JSON" end
	local size = self.sizes[number]
	local texts = {} --: is(texts, List(String))
	for i, one in ipairs(held) do
		local text = one.read_text_range(0, one.byte_count)
		if not text then return false, "what undo needs can't be read" end
		texts[i] = text
	end
	writer.append(line)
	for _, text in ipairs(texts) do writer.append(text) end
	if #held > 0 then writer.append("\n") end
	if size then
		let_go(self, number, held, size + #line)
		self.sizes[number] = size + #line + (#held > 0 and sum(held) + 1 or 0)
	end
	return true, nil
end

-- take: as kept_json.read_edits has it.
--: Take = Function({ Number }, { edits.TextSource })
local function read_step(line, take)
	--: is(line, String); is(take, Take)
	--: returns(Step)
	local f = values.expect_fields(json.parse_surrogateescape(line))
	local kind = values.expect_text(f.is)
	if kind == "undo" then return { discriminator = "undo" } elseif kind == "redo" then return { discriminator = "redo" } end
	local edit = kept_json.read_edits(f.edit, take)[1]
	if not edit then error("no edit", 0) end
	if kind == "more" then return { discriminator = "more", edit = edit } end
	return { discriminator = "new", edit = edit }
end

local function do_again(on, step)
	--: is(on, edits.Text); is(step, Step)
	--: returns()
	if step.discriminator == "new" then on:replay_edit(step.edit)
	elseif step.discriminator == "more" then
		on:undo()
		on:replay_edit(step.edit)
	elseif step.discriminator == "undo" then on:undo()
	else on:redo() end
end

-- A file, read in parts where that's possible, as it can be some hundred MB.
--   bytes(from, count): fewer at its end. line(from) -> the line that begins there, without its "\n", and where the next one begins; nil if there is no whole one
--: Source = { bytes = Function({ Number, Number }, { String }), line = Function({ Number }, { Optional(String), Number }) }
local function opened(self, number)
	--: is(self, Journal); is(number, Number)
	--: returns(Optional(Source))
	local name, part = PREFIX .. number, self.disk.part
	local all = nil --: is(all, Optional(String))
	if part then all = part(name, 0, 0) else all = self.disk.read(name) end
	local whole = all
	if not whole then return nil end
	local function bytes(from, count)
		--: is(from, Number); is(count, Number)
		--: returns(String)
		if part then return part(name, from, count) or "" end
		return whole:sub(from + 1, from + count)
	end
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

-- The first line, and where what follows it begins; nil if the program ended before it and the long text after it were written.
local function first_line(source)
	--: is(source, Source)
	--: returns(String, Optional(Number))
	local first, after = source.line(0)
	if not first then return "", nil end
	-- Only that of a long text says so.
	if first:find('"bytes":%d') then
		local f = values.expect_fields(json.parse_surrogateescape(first))
		if f.bytes and source.bytes(after + values.expect_number(f.bytes) + (f.held and values.expect_number(f.held) or 0), 1) ~= "\n" then return first, nil end
	end
	return first, after
end

-- In parts, as reading takes twice the memory of each for a moment.
local READ = 8 * 2 ^ 20
local function long_text(source, from, bytes)
	--: is(source, Source); is(from, Number); is(bytes, Number)
	--: returns(pieces.PieceTree)
	local all, at = pieces.from_text(""), 0
	while at < bytes do
		local text = source.bytes(from + at, math.min(READ, bytes - at))
		if text == "" then error("it isn't all there", 0) end
		all, at = pieces.concatenate(all, pieces.from_text(text)), at + #text
	end
	return all
end

function Journal:text(number)
	--: is(number, Number)
	--: returns(Optional(Written))
	local source = opened(self, number)
	if not source then return nil end
	local first, from = first_line(source)
	-- The program ended while the text was written.
	if not from then return nil end
	local worked, value = pcall(function()
		local f = values.expect_fields(json.parse_surrogateescape(first))
		local bytes = f.bytes and values.expect_number(f.bytes)
		local content = bytes and long_text(source, from, bytes) or pieces.from_text(values.expect_text(f.text))
		-- Where the next line begins, or the next long text behind one.
		local at = bytes and from + bytes or from
		local function take(count)
			--: is(count, Number)
			local begins = at
			at = at + count
			return { byte_count = count, read_text_range = reads(self, number, begins) or function(one, other) return source.bytes(begins + one, other - one) end }
		end
		--: is(take, Take)
		local done, undone = kept_json.read_edits(f.done, take), kept_json.read_edits(f.undone, take)
		if bytes then at = at + 1 end
		local on = edits.new({ multiline = true, now_ms = function() return 0 end, saved_state = { content = content, anchor = values.expect_number(f.anchor), caret = values.expect_number(f.caret), affinity = values.expect_text(f.affinity), undo_stack = done, redo_stack = undone } })
		-- The last line is incomplete if the program ended while writing it. Stop at the first invalid line, because later edits apply to a text that includes it.
		while true do
			local line, after = source.line(at)
			if not line then break end
			at = after
			if not pcall(function()
				local step = read_step(line, take)
				if at > after then
					if source.bytes(at, 1) ~= "\n" then error("it isn't all there", 0) end
					at = at + 1
				end
				do_again(on, step)
			end) then break end
		end
		local saved = on:create_saved_state()
		if not saved then error("nothing", 0) end
		local out = { of = values.expect_text(f.of), name = values.expect_text(f.name), saved = saved } --: is(out, Written)
		return out
	end)
	return worked and value or nil
end

function Journal:forget(number)
	--: is(number, Number)
	--: returns()
	local writer = self.writers[number]
	if writer then writer.close() end
	self.writers[number], self.sizes[number] = nil, nil
	self.disk.remove(PREFIX .. number)
end

function Journal:others(known)
	--: is(known, Set(Number))
	--: returns(List(Other))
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

M.Journal = Journal

M.Disk = Disk
return M
