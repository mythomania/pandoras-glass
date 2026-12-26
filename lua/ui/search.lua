-- Searching within the displayed content, with Ctrl+F: the search bar, as things of a page (ui.things), and its keyboard behavior. The content implements the search itself (Searched), so all of it is
-- searched, whether visible or not. This is different from filtering, which hides items, and from searching a store.
--
--   search.new(kept) -> Search. ui.shown has one per window, for the documents in it
--   search:open(name, searched): shows the bar next to the thing with this name. If it's already open, selects the text in it. search:close(): returns the focus to where it was
--   search.searched: what is being searched, or nil. search:bar() -> the bar, or nil
--   Keys, as in most browsers and editors: Enter, F3 and Ctrl+G go to the next match, Shift+F3 and Ctrl+Shift+G to the previous one, and Escape closes the bar
--
--   Searched: find(text): marks all matches, and goes to the first one after the position where the search started; "": removes the marks. go(by): moves by this many matches, wrapping around
--     state() -> State: count; at: the index of the current match, nil if none is current; is_done: whether the search is complete; said: the text of the current match, for screen readers
--   Callers of state() inside changes.reading are notified when it changes. After the content changes, it describes the new content, without moving to another match
--
-- Web pages don't use this: a document's complete text is in its frame, so the browser's search finds it.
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
	if count == 0 then return state.is_done and "No results" or "Searching…" end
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
