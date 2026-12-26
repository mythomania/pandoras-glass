-- Searching what is shown, with Ctrl+F: the bar for it, as things of a page (ui.things), and what its keys do. What is shown answers for its own content (Searched), so all of it is
-- searched, seen or not. It is neither filtering, which leaves something out, nor asking a store for things.
--
--   search.new(kept) -> Search. ui.shown has one for each window, for the documents in it
--   search:open(name, searched): beside what is called that; again: the text that was looked for is chosen, so that another can be typed. search:close(): the focus goes back to where it was
--   search.searched: what is being searched, or nil. search:bar() -> the bar, or nil
--   What the bar's keys do is what browsers and editors have in common: Enter and F3 go on, Shift+F3 back, also Ctrl+G and Ctrl+Shift+G, and Escape closes it
--
--   Searched: find(text): marks all that has it, and goes to the first from where one was before the first letter; "": nothing is marked any more. go(by): so many further, or back; round the end
--     state() -> State: count; at: which of them one is at, nil if it's none of them; is_done: whether that is all; said: what is written there, for who can't see it
--   Whoever calls state() inside changes.reading is told when it's another. After the content has changed it is about what is there now, and nobody is moved anywhere
--
-- In a web page there is none of this: all of a document's text is in its frame, so the browser's own search finds it.
local changes = require("things.changes")
local fields = require("ui.field")
local keeping = require("ui.kept")
local looks = require("ui.looks")
local things = require("ui.things")

local M = {}

--: State = { count = Number, at = Optional(Number), is_done = Boolean, said = String }
--: Searched = { find = Function({ String }, {}), go = Function({ Number }, {}), state = Function({}, { State }) }

local Search = {}
Search.__index = Search

local LOOK = looks.sheet({ search = { lay = { kind = "across", gap = 0.5 } } })

function M.new(kept)
	--: is(kept, keeping.Kept)
	local self = setmetatable({ kept = kept, changes = changes.new(), name = "", searched = nil, back = nil }, Search)
	--: is(self.searched, Optional(Searched)); is(self.back, Optional(String))
	return self
end

local function field_of(self)
	--: is(self, Search)
	local options = { now_ms = function() return 0 end, changed = function(text)
		local searched = self.searched
		if searched then searched.find(text()) end
	end }
	--: is(options, fields.Options)
	return self.kept:field("\0search", options)
end

function Search:open(name, searched)
	--: is(name, String); is(searched, Searched)
	local before, field = self.searched, field_of(self)
	if before ~= searched then
		if before then before.find("") else self.back = self.kept:state().at end
		self.name, self.searched = name, searched
		searched.find(field:text())
		self.changes:wrote("")
	end
	field.on:select_all()
	field:ask()
end

function Search:close()
	local searched = self.searched
	if not searched then return end
	self.searched = nil
	searched.find("")
	local back = self.back
	if back then self.kept:state():ask(back) end
	self.changes:wrote("")
end

local function words(state)
	--: is(state, State)
	local count, at = state.count, state.at
	if count == 0 then return state.is_done and "Nothing found" or "Searching" end
	local all = ("%d"):format(count) .. (state.is_done and "" or " so far")
	if not at then return all .. " found" end
	return ("%d of "):format(at) .. all .. (state.said ~= "" and ": " .. state.said or "")
end
--: is_function(words, { State }, { String })

function Search:bar()
	self.changes:read("")
	local searched = self.searched
	if not searched then return nil end
	local field = field_of(self)
	field:shown()
	local text, none = field:text(), false
	local state = searched.state()
	none = state.count == 0
	return { kind = "group", key = "\0search", label = "Find in " .. self.name, look = LOOK.search, children = {
		{ kind = "field", key = "text", label = "Find in " .. self.name, field = field, search = true, done = function(how)
			--: is(how, String)
			if how == "enter" then searched.go(1) elseif how == "escape" then self:close() end
		end },
		{ kind = "button", key = "back", text = "Previous", off = none, keys = { "shift+f3", "ctrl+shift+g" }, press = function() searched.go(-1) end },
		{ kind = "button", key = "on", text = "Next", off = none, keys = { "f3", "ctrl+g" }, press = function() searched.go(1) end },
		{ kind = "button", key = "close", text = "Close", keys = { "escape" }, press = function() self:close() end },
		{ kind = "text", key = "found", text = text ~= "" and words(state) or "", live = "status" },
	} }
end
--: is_function(Search.bar, { Search }, { Optional(things.Group) })

M.Search = Search

return M
