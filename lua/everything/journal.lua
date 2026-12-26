-- What the program is to have again after a new start, however it ended. All of it is written now and then; what is typed in between is written down edit by edit, before anything else
-- happens, so that not even the last letter goes with a program that is killed. Only a power cut can take what the disk hadn't stored yet.
--
--   journal.new(disk, log) -> journal
--     disk: of one directory, by the names in it: read(name) -> bytes or nil. replace(name, bytes) -> whether it could, and why not: there is always the old one or the new one.
--       begin(name) -> writer, or nil and why: a new file, whatever was there; writer.add(text) -> whether it could, and why not; writer.close(). remove(name)
--   journal:load() -> what was kept, with what was typed since, as JSON; nil: nothing
--   journal:keep(state): all of it, as JSON with an object outside. What was typed before that is in it
--   journal:typed(window, field, from, to, text): bytes [from, to) of that field are `text` now. window: `number` in that window's own JSON, as it was kept last
--   journal:looks(window, view): that window's `view` is another one now
--
-- The state says which file has the edits that came after it, so the two always belong together, wherever this is interrupted.
local edits = require("text.edit")
local json = require("web.json")
local kept_json = require("ui.kept_json")
local values = require("web.values")

local M = {}

--: local Json = json.Json
--: Writer = { add = Function({ String }, { Boolean, Optional(String) }), close = Function({}, {}) }
--: Disk = { read = Function({ String }, { Optional(String) }), replace = Function({ String, String }, { Boolean, Optional(String) }), begin = Function({ String }, { Optional(Writer), Optional(String) }), remove = Function({ String }, {}) }

local Journal = {}
Journal.__index = Journal

function M.new(disk, log)
	--: is(disk, Disk)
	--: is(log, Function({ String }, {}))
	local self = setmetatable({ disk = disk, log = log, name = "open.json", number = 0, writer = nil, before = "", is_failing = false }, Journal)
	--: is(self.number, Number); is(self.writer, Optional(Writer)); is(self.before, String); is(self.name, String); is(self.is_failing, Boolean)
	return self
end

local function edits_of(self, number)
	--: is(self, Journal)
	--: is(number, Number)
	return (self.name:gsub("%.json$", "")) .. ".typed." .. number
end

local function object(fields)
	--: is(fields, Map(String, Json))
	return { is = "object", fields = fields }
end
--: is_function(object, { Map(String, Json) }, { Json })

-- Does the edits to the fields again that a window's own JSON has, so that they can be undone, too.
local function typed_again(windows, lines)
	--: is(windows, List(Json))
	--: is(lines, String)
	local by_number = {} --: is(by_number, Map(Number, Map(String, Json)))
	local texts = {} --: is(texts, Map(Number, Map(String, edits.Text)))
	for _, one in ipairs(windows) do
		attempt(function()
			local fields = values.fields(one)
			by_number[values.number(fields.number)] = fields
			return true
		end)
	end
	-- The last line isn't whole if the program ended in the middle of it.
	for line in lines:gmatch("([^\n]*)\n") do
		local is_read = attempt(function()
			local f = values.fields(json.read_any(line))
			local view, viewed = f.view, by_number[values.number(f.window)]
			if view ~= nil then
				if viewed then viewed.view = view end
				return true
			end
			local number, field, from, to, text = values.number(f.window), values.text(f.field), values.number(f.from), values.number(f.to), values.text(f.text)
			local own = by_number[number]
			local kept = own and own.kept
			if not kept then return true end
			local known = texts[number] or {} --: is(known, Map(String, edits.Text))
			texts[number] = known
			local on = known[field]
			if not on then
				local there = kept_json.read(kept).fields[field]
				if not there then return true end
				on = edits.new({ multiline = true, now_ms = function() return 0 end, saved = { text = there.text, anchor = there.anchor, caret = there.caret, affinity = there.affinity, done = there.done, undone = there.undone } })
				known[field] = on
			end
			if from < 0 or from > to or to > #on.text then error("an edit that doesn't fit", 0) end
			on:replace(from, to, text, text ~= "" and "type" or "delete_before")
			return true
		end)
		-- What comes after one that can't be read would be put into another text than it was typed into.
		if not is_read then break end
	end
	for number, known in pairs(texts) do
		local own = by_number[number]
		local before = own and own.kept
		if own and before then
			local kept = kept_json.read(before)
			for name, on in pairs(known) do
				local out = on:out()
				if out then kept.fields[name] = { text = out.text, anchor = out.anchor, caret = out.caret, affinity = out.affinity, done = out.done, undone = out.undone } end
			end
			own.kept = kept_json.write(kept)
		end
	end
end
--: is_function(typed_again, { List(Json), String }, {})

function Journal:load()
	local text = self.disk.read(self.name)
	if not text then return nil end
	local state = json.read_any(text)
	if type(state) ~= "table" or state.is ~= "object" then
		-- It isn't written over, as somebody may want what is in it.
		local new = "open.new.json"
		self.log("What was open can't be read. It stays in " .. self.name .. ", and from now on it's kept in " .. new .. ".")
		self.name = new
		return nil
	end
	local number, all = state.fields.typed, attempt(function() return values.items(state.fields.windows) end)
	if type(number) == "number" then
		self.number = number
		local lines = self.disk.read(edits_of(self, number))
		if lines and all then typed_again(all, lines) end
		-- One that was left when the program ended between the two.
		self.disk.remove(edits_of(self, number - 1))
	end
	-- The windows of this run count from the start again.
	for _, one in ipairs(all or {}) do
		attempt(function()
			values.fields(one).number = nil
			return true
		end)
	end
	return state
end
--: is_function(Journal.load, { Journal }, { Optional(Json) })

local function failed(self, why)
	--: is(self, Journal)
	--: is(why, Optional(String))
	-- Once, and not for each letter.
	if not self.is_failing then self.log("What is open couldn't be kept: " .. (why or "")) end
	self.is_failing = true
end
--: is_function(failed, { Journal, Optional(String) }, {})

function Journal:keep(state)
	--: is(state, Json)
	local own = type(state) == "table" and state.is == "object" and state.fields or nil
	if not own then return end
	own.typed = nil
	local same, wrong = attempt(function() return json.write_any(state) end)
	if not same then return failed(self, wrong) end
	-- Nothing is different, also not by an edit that was taken back since.
	if same == self.before and not self.is_failing then return end
	local next_ = self.number + 1
	local writer, why = self.disk.begin(edits_of(self, next_))
	if not writer then return failed(self, why) end
	own.typed = next_
	local ok, trouble = self.disk.replace(self.name, json.write_any(object(own)))
	if not ok then
		writer.close()
		self.disk.remove(edits_of(self, next_))
		return failed(self, trouble)
	end
	local old = self.writer
	if old then old.close() end
	self.disk.remove(edits_of(self, self.number))
	self.number, self.writer, self.before, self.is_failing = next_, writer, same, false
end
--: is_function(Journal.keep, { Journal, Json }, {})

local function add(self, own)
	--: is(self, Journal)
	--: is(own, Map(String, Json))
	-- What was kept before that isn't all any more.
	self.before = ""
	local writer = self.writer
	if not writer then return end
	local line, wrong = attempt(function() return json.write_any(object(own)) .. "\n" end)
	if not line then return failed(self, wrong) end
	local ok, why = writer.add(line)
	if not ok then failed(self, why) end
end
--: is_function(add, { Journal, Map(String, Json) }, {})

function Journal:typed(window, field, from, to, text)
	--: is(window, Number); is(field, String); is(from, Number); is(to, Number); is(text, String)
	add(self, { window = window, field = field, from = from, to = to, text = text })
end

function Journal:looks(window, view)
	--: is(window, Number)
	--: is(view, Json)
	add(self, { window = window, view = view })
end
--: is_function(Journal.looks, { Journal, Number, Json }, {})

M.Journal = Journal

return M
