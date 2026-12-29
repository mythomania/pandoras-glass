-- Help while typing in a field (ui.field): marked problems, suggestions for how it goes on, and explanations, from any number of Helpers (writing.helper). This is its state and what the keys do;
-- ui.help_popup shows the popup, and ui.tree the marks.
--
--   field_help.new({ on, tools, name, wants, say, told, visit }) -> help, for ui.field's help_with. on: the text (text.edit). name: what the Helpers call it, as in their changes. wants(): the settings now
--     say(text): tells the user. told(): the marks or the popup have changed
--     elsewhere(changes): makes changes in several files, which the user sees first; nil: such changes aren't offered. They have the paths of other files as names, if the folder of the Helper is known
--     visit(spots, title): goes to the only TextSpot, or lets the user choose one of several; nil: only what is in this text can be gone to
--   help:add(helper, name, folder, waits) -> remove(). name: what this Helper calls the text; nil: as all do. The rest is as writing.helped's, as is help:ask_again(helper)
--   help:edits(): the text is going to be edited
--   help:marks(from, to) -> the problems to mark in these bytes, sorted. {}: the user doesn't want any
--   help:can(what) -> whether this command makes sense now: "problems", "complete", "explain", "fix", "definitions", "uses"
--   help:next_problem(by), help:complete(), help:explain(), help:fix(), help:go_to_definition(), help:list_uses(): the commands
--   help.popup: the Popup, or nil. at: the byte that it's about. texts: what it says. items: what can be chosen, active: the index of the current one, 0: none
--     has_keys: whether Up, Down, Enter and Tab are for the items
--     help:choose(index), help:close_popup()
--   For the field: help:typed(text) after something was typed, help:touched() after any change to the text or the selection, help:key(e) and help:takes(e): whether a key is for the popup,
--     help:hover(at, text): the pointer is over this byte, nil: over none. text: what stands there instead, as Markdown, if it's more than its own words, such as folded lines. help:hold(whether): the pointer is over the popup, which stays then
--   help:says() -> the popup in words, for a screen reader; "": there is none. field_help.plain(text): Markdown as text. field_help.said(one): one of texts with its kind
--   help.changes: whoever shows the popup reads it. help:close()
local changes = require("things.changes")
local edits = require("text.edit")
local helped = require("writing.helped")
local helpers = require("writing.helper")
local pieces = require("text.pieces")
local results = require("results")
local short_markdown = require("documents.short_markdown")

local M = {}

local max, min = math.max, math.min

-- HOVER_MS: how long the pointer rests before something is explained. LEAVE_MS: how long the popup stays after the pointer has left, so that the pointer can reach it (WCAG 2.2, 1.4.13). PAGE: the items that Page Up and Page Down move by.
local HOVER_MS, LEAVE_MS, PAGE = 450, 350, 8
-- After so long without an answer, the user is told that somebody looks for it.
local SLOW_MS = 700
-- The most bytes of a word that is completed.
local LONGEST = 200

-- problems: marked, and explained under the pointer. completion: suggestions appear while typing. explanations: what is under the pointer is explained. The commands work without these, except that nothing is marked without problems.
--: Wants = { problems = Boolean, completion = Boolean, explanations = Boolean }
--: Options = { on = edits.Text, tools = results.Tools, name = String, wants = Function({}, { Wants }), say = Function({ String }, {}), told = Function({}, {}), elsewhere = Optional(Function({ List(helpers.TextChange) }, {})), visit = Optional(Function({ List(TextSpot), String }, {})) }
-- A place that somebody can go to. spot_path: of its file; nil: it's in this text
--: TextSpot = { spot_path = Optional(String), spot_place = helpers.TextPlace }
-- kind: of a problem, else nil.
--: Said = { kind = Optional(helpers.ProblemKind), text = String }
--: Item = { label = String, about = Optional(String), changes = List(helpers.TextChange) }
--: PopupKind = OneOf("completion", "fixes", "about")
-- to: the end of what it's about. caret: where the caret was when it was opened, or after the last typed letter. is_called: the user asked for it with a command. by_pointer: it belongs to the pointer and not to the caret.
--: Popup = { kind = PopupKind, at = Number, texts = List(Said), items = List(Item), active = Number, has_keys = Boolean, caret = Number, is_called = Boolean, by_pointer = Boolean, to = Number }
-- As ui.control's Key.
--: Key = { key = Optional(String), shift = Boolean, ctrl = Boolean, alt = Boolean, super = Boolean }

-- Not only the color says what kind of problem it is.
local KINDS = { mistake = "Error", doubt = "Warning", hint = "Hint" } --: is(KINDS, Map(String, String))
-- An explanation is cut after so many bytes.
local MOST = 1200

local function plain(text)
	--: is(text, String)
	return short_markdown.plain(text, MOST)
end
--: is_function(plain, { String }, { String })

-- Only an explanation is Markdown: the message of a problem can have a "*" or "_" that means itself.
local function said(one)
	--: is(one, Said)
	local kind = KINDS[one.kind or ""]
	if not kind then return plain(one.text) end
	return kind .. ": " .. short_markdown.cut(one.text:gsub("^%s+", ""):gsub("%s+$", ""), MOST)
end
--: is_function(said, { Said }, { String })
M.plain, M.said, M.MOST = plain, said, MOST

local Help = {}
Help.__index = Help

local function nothing() end

function M.new(o)
	--: is(o, Options)
	local on, told = o.on, o.told
	local all = helped.new({ tools = o.tools, content = function() return on.content end, told = told })
	local popup, stop, hovered = nil, nothing, nil --: is(popup, Optional(Popup)); is(stop, Function({}, {})); is(hovered, Optional(Number))
	-- stop: ends the question that the next popup waits for. moves: another number each time that the pointer moves to something else.
	local self = setmetatable({ o = o, on = on, helped = all, popup = popup, stop = stop, hovered = hovered, moves = 0, is_held = false, is_edited = false, unfollow = nothing, changes = changes.new() }, Help)
	self.unfollow = on:follow(function(from, to, text)
		all:replaced(from, to, text)
		self.is_edited = true
		local open = self.popup
		if not open then return end
		-- What is suggested stays right while the word is typed on, until the Helpers have said what fits now.
		local by, is_lost = #text - (to - from), false
		for _, item in ipairs(open.items) do
			for _, one in ipairs(item.changes) do
				if one.name ~= o.name or one.to_byte < from then continue end
				if one.from_byte >= to and one.from_byte > from then one.from_byte, one.to_byte = one.from_byte + by, one.to_byte + by
				elseif one.from_byte <= from and one.to_byte >= to then one.to_byte = one.to_byte + by
				else is_lost = true end
			end
		end
		if open.at >= to and open.at > from then open.at = open.at + by end
		if is_lost or open.kind ~= "completion" then self:close_popup() end
	end)
	return self
end

function Help:add(helper, name, folder, waits)
	--: is(helper, helpers.Helper); is(name, Optional(String)); is(folder, Optional(String)); is(waits, Optional(Boolean))
	local remove = self.helped:add(helper, name or self.o.name, folder, waits)
	if self.on.can_change then self.helped:need() end
	-- What can be done may be another now.
	self.o.told()
	return remove
end
--: is_function(Help.add, { Help, helpers.Helper, Optional(String), Optional(String), Optional(Boolean) }, { Function({}, {}) })

function Help:ask_again(helper)
	--: is(helper, Optional(helpers.Helper))
	self.helped:ask_again(helper)
end

function Help:edits() self.helped:need() end

-- The same changes, with the names that hold for all Helpers: of this text its own, and of others their paths.
local function renamed(self, all, by)
	--: is(self, Help); is(all, List(helpers.TextChange)); is(by, helped.Line)
	local out = {} --: is(out, List(helpers.TextChange))
	for i, one in ipairs(all) do
		out[i] = { name = one.name == by.name and self.o.name or (by.helper_folder or "") .. "/" .. one.name, from_byte = one.from_byte, to_byte = one.to_byte, text = one.text }
	end
	return out
end
--: is_function(renamed, { Help, List(helpers.TextChange), helped.Line }, { List(helpers.TextChange) })

function Help:marks(from, to)
	--: is(from, Number); is(to, Number)
	if not self.o.wants().problems then return {} end
	return self.helped:problems_between(from, to)
end
--: is_function(Help.marks, { Help, Number, Number }, { List(helped.Found) })

function Help:can(what)
	--: is(what, String)
	if not self.helped:has_any() then return false end
	if what == "problems" then return self.o.wants().problems end
	if what == "definitions" or what == "uses" then
		return self.helped:can(function(text)
			--: is(text, helpers.OpenText)
			return (what == "uses" and text.find_uses or what == "definitions" and text.find_definitions) ~= nil
		end)
	end
	return self.on.can_change or what == "explain"
end
--: is_function(Help.can, { Help, String }, { Boolean })

local function show(self, popup)
	--: is(self, Help); is(popup, Optional(Popup))
	if not popup and not self.popup then return end
	self.popup = popup
	self.changes:wrote("")
	self.o.told()
end
--: is_function(show, { Help, Optional(Popup) }, {})

function Help:close_popup()
	self.stop()
	self.stop, self.is_held = nothing, false
	show(self, nil)
end

-- Problems -----------------------------------------------------------------------------------

local function said_of(found)
	--: is(found, List(helped.Found))
	local out = {} --: is(out, List(Said))
	for i, one in ipairs(found) do out[i] = { kind = one.problem.kind, text = one.problem.message } end
	return out
end
--: is_function(said_of, { List(helped.Found) }, { List(Said) })

-- Whether all of these changes can be made from here.
local function can_make(self, all)
	--: is(self, Help); is(all, List(helpers.TextChange))
	if self.o.elsewhere then return true end
	for _, one in ipairs(all) do if one.name ~= self.o.name then return false end end
	return true
end
--: is_function(can_make, { Help, List(helpers.TextChange) }, { Boolean })

-- told: the fixes for what is wrong at this place, once they are known.
local function find_fixes(self, at, told)
	--: is(self, Help); is(at, Number); is(told, Function({ List(helped.Found), List(Item) }, {}))
	local is_over = false
	local running = {} --: is(running, List(results.Running))
	local stop = self.helped:ask_problems(function()
		local found = self.helped:problems_at(at)
		local left, items = #found, {} --: is(items, List(List(Item)))
		if left == 0 then return told(found, {}) end
		for i, one in ipairs(found) do
			items[i] = {}
			running[#running + 1] = one.problem.list_fixes(function(listed)
				--: is(listed, results.Result(List(helpers.Fix)))
				local own = {} --: is(own, List(Item))
				for _, fix in ipairs(listed.is == "done" and listed.value or {}) do
					local all = renamed(self, fix.changes, one.line)
					if can_make(self, all) then own[#own + 1] = { label = fix.title, about = nil, changes = all } end
				end
				items[i], left = own, left - 1
				if left > 0 or is_over then return end
				is_over = true
				local all = {} --: is(all, List(Item))
				for _, these in ipairs(items) do for _, item in ipairs(these) do all[#all + 1] = item end end
				told(found, all)
			end)
		end
	end)
	return function()
		is_over = true
		stop()
		for _, one in ipairs(running) do one.stop() end
	end
end
--: is_function(find_fixes, { Help, Number, Function({ List(helped.Found), List(Item) }, {}) }, { Function({}, {}) })

function Help:word_at(at)
	--: is(at, Number)
	local content = self.on.content
	local begins = max(0, at - LONGEST)
	local before, after = pieces.between(content, begins, at):match("[%w_\128-\255]*$"), pieces.between(content, at, min(content.bytes, at + LONGEST)):match("^[%w_\128-\255]*")
	return at - #(before or ""), at + #(after or "")
end
--: is_function(Help.word_at, { Help, Number }, { Number, Number })

-- What is known about a place: its problems at once, and what the Helpers say about it when that comes.
local function show_about(self, at, by_pointer, with_explanation)
	--: is(self, Help); is(at, Number); is(by_pointer, Boolean); is(with_explanation, Boolean)
	self:close_popup()
	local found = self:marks(at, at)
	local first, explained, fixes = found[1], {}, {} --: is(explained, List(Said)); is(fixes, List(Item))
	local from, to = self:word_at(at)
	local popup = { kind = "about", at = first and first.from_byte or from, to = first and first.to_byte or to, texts = said_of(found), items = {}, active = 0, has_keys = false, caret = self.on.caret, is_called = not by_pointer, by_pointer = by_pointer } --: is(popup, Popup)
	local function shown_now()
		-- It was closed meanwhile.
		if self.popup ~= popup and #popup.texts > 0 then return end
		local texts = said_of(found)
		for _, one in ipairs(explained) do texts[#texts + 1] = one end
		popup.texts, popup.items = texts, fixes
		if #texts > 0 then show(self, popup) end
	end
	if first then show(self, popup) end
	local stop_fixes, stop_explaining = nothing, nothing --: is(stop_fixes, Function({}, {})); is(stop_explaining, Function({}, {}))
	if first and self.on.can_change then
		stop_fixes = find_fixes(self, at, function(_, items)
			fixes = items
			shown_now()
		end)
	end
	if with_explanation then
		stop_explaining = self.helped:ask(function(text, told_one)
			--: is(text, helpers.OpenText); is(told_one, results.Told(String))
			local explain = text.explain
			return explain and explain(at, told_one)
		end, function(all, troubles)
			--: is(all, List(helped.HelperAnswer(String))); is(troubles, List(String))
			for _, one in ipairs(all) do if one.told_value:find("%S") then explained[#explained + 1] = { kind = nil, text = one.told_value } end end
			shown_now()
			if not by_pointer and #popup.texts == 0 then self.o.say(troubles[1] or "No information") end
		end, by_pointer)
	end
	self.stop = function()
		stop_fixes()
		stop_explaining()
	end
end
--: is_function(show_about, { Help, Number, Boolean, Boolean }, {})

function Help:next_problem(by)
	--: is(by, Number)
	self:close_popup()
	local on = self.on
	self.stop = self.helped:ask_problems(function(is_whole)
		local all = self.helped.problems
		local first, last, best = all[1], all[#all], nil --: is(best, Optional(helped.Found))
		if not first or not last then return self.o.say(self.helped:troubles()[1] or is_whole and "No errors" or "Still checking for errors") end
		for _, one in ipairs(all) do
			if by > 0 and one.from_byte > on.caret then
				best = one
				break
			elseif by < 0 and one.from_byte < on.caret then best = one end
		end
		best = best or by > 0 and first or last
		on:select(best.from_byte, best.from_byte)
		show_about(self, best.from_byte, false, false)
		self.o.told()
	end)
end

function Help:explain() show_about(self, self.on.caret, false, true) end

function Help:fix()
	self:close_popup()
	local at, on = self.on.caret, self.on
	self.stop = find_fixes(self, at, function(found, items)
		--: is(found, List(helped.Found)); is(items, List(Item))
		local first = found[1]
		if not first then return self.o.say("No error here") end
		if #items == 0 then return self.o.say("No fixes available") end
		show(self, { kind = "fixes", at = first.from_byte, to = first.to_byte, texts = said_of(found), items = items, active = 1, has_keys = true, caret = on.caret, is_called = true, by_pointer = false })
	end)
end

-- Places -------------------------------------------------------------------------------------

-- find(text, at, told): asks one Helper for places, or nil if it can't. none: said if there are none. title: of the list of several.
local function look_for(self, title, none, find)
	--: is(self, Help); is(title, String); is(none, String); is(find, Function({ helpers.OpenText, Number, results.Told(List(helpers.TextPlace)) }, { Optional(results.Running) }))
	self:close_popup()
	local on, o, is_over = self.on, self.o, false
	local at, is_said = on.caret, false
	local stop = self.helped:ask(function(text, told_one)
		--: is(text, helpers.OpenText); is(told_one, results.Told(List(helpers.TextPlace)))
		return find(text, at, told_one)
	end, function(all, troubles)
		--: is(all, List(helped.HelperAnswer(List(helpers.TextPlace)))); is(troubles, List(String))
		is_over = true
		local spots, known = {}, {} --: is(spots, List(TextSpot)); is(known, Set(String))
		for _, one in ipairs(all) do
			for _, place in ipairs(one.told_value) do
				local folder, path = one.by_line.helper_folder, nil --: is(path, Optional(String))
				if place.name ~= one.by_line.name then
					if not folder then continue end
					path = folder .. "/" .. place.name
				end
				local key = (path or "") .. "\0" .. place.from_byte
				if known[key] or not path and place.to_byte > on:length() then continue end
				known[key], spots[#spots + 1] = true, { spot_path = path, spot_place = place }
			end
		end
		if #spots == 0 then return o.say(troubles[1] or none) end
		if is_said then o.say("") end
		local visit, own = o.visit, {} --: is(own, List(TextSpot))
		if visit then return visit(spots, title) end
		for _, one in ipairs(spots) do if not one.spot_path then own[#own + 1] = one end end
		local first = own[1]
		if not first then return o.say(none) end
		on:select(first.spot_place.from_byte, first.spot_place.to_byte)
		o.told()
	end)
	o.tools.wake(function()
		if is_over then return end
		is_said = true
		o.say("Searching…")
	end, o.tools.now_ms() + SLOW_MS)
	self.stop = function()
		if is_said and not is_over then o.say("") end
		is_over = true
		stop()
	end
end
--: is_function(look_for, { Help, String, String, Function({ helpers.OpenText, Number, results.Told(List(helpers.TextPlace)) }, { Optional(results.Running) }) }, {})

function Help:go_to_definition()
	look_for(self, "Definitions", "No definition found", function(text, at, told)
		local find = text.find_definitions
		return find and find(at, told)
	end)
end

function Help:list_uses()
	look_for(self, "Uses", "No uses found", function(text, at, told)
		local find = text.find_uses
		return find and find(at, told)
	end)
end

-- Completing ---------------------------------------------------------------------------------

local function suggest(self, is_called)
	--: is(self, Help); is(is_called, Boolean)
	self.stop()
	local on = self.on
	local at = on.caret
	self.stop = self.helped:ask(function(text, told_one)
		--: is(text, helpers.OpenText); is(told_one, results.Told(List(helpers.Completion)))
		local complete = text.complete
		return complete and complete(at, told_one)
	end, function(lists, troubles)
		--: is(lists, List(helped.HelperAnswer(List(helpers.Completion)))); is(troubles, List(String))
		if on.caret ~= at then return end
		local items, begins, known = {}, at, {} --: is(items, List(Item)); is(known, Set(String))
		for _, all in ipairs(lists) do
			for _, one in ipairs(all.told_value) do
				local own = renamed(self, one.changes, all.by_line)
				if known[one.label] or not can_make(self, own) then continue end
				known[one.label] = true
				for _, change in ipairs(own) do
					if change.name == self.o.name and change.from_byte <= at and at <= change.to_byte then begins = min(begins, change.from_byte) end
				end
				items[#items + 1] = { label = one.label, about = one.explanation, changes = own }
			end
		end
		-- What is there already isn't suggested, unless the user asks.
		local only = #items == 1 and items[1]
		local change = only and only.changes[1]
		if change and not is_called and on:between(change.from_byte, change.to_byte) == change.text then items = {} end
		if #items == 0 then
			if is_called and not self.popup then self.o.say(troubles[1] or "No suggestions") end
			return self:close_popup()
		end
		show(self, { kind = "completion", at = begins, to = at, texts = {}, items = items, active = is_called and 1 or 0, has_keys = true, caret = at, is_called = is_called, by_pointer = false })
	end, not is_called)
end
--: is_function(suggest, { Help, Boolean }, {})

local function is_single(self)
	--: is(self, Help)
	local on = self.on
	return #on.selected == 1 and on.anchor == on.caret
end
--: is_function(is_single, { Help }, { Boolean })

function Help:complete()
	self:close_popup()
	if is_single(self) then suggest(self, true) end
end

function Help:typed(text)
	--: is(text, String)
	if self.popup or not self.o.wants().completion or not self.on.can_change or not is_single(self) then return end
	if text:find("^[%w_$\"']$") or text:find("^[\128-\255]") then suggest(self, false) end
end

-- Only what goes on as the word was typed so far.
local function narrowed(self, popup)
	--: is(self, Help); is(popup, Popup)
	local out, on = {}, self.on --: is(out, List(Item))
	local word = pieces.between(on.content, popup.at, min(on.caret, popup.at + LONGEST)):gsub("^[\"']", ""):lower()
	for _, item in ipairs(popup.items) do if item.label:sub(1, #word):lower() == word then out[#out + 1] = item end end
	return out
end
--: is_function(narrowed, { Help, Popup }, { List(Item) })

function Help:touched()
	local popup, on, was_edited = self.popup, self.on, self.is_edited
	self.is_edited = false
	if not popup or popup.by_pointer and not was_edited then return end
	if not was_edited and popup.caret == on.caret and is_single(self) then return end
	if popup.kind ~= "completion" or not was_edited or not is_single(self) or on.caret <= popup.at and not popup.is_called or on.caret < popup.at then return self:close_popup() end
	popup.items, popup.caret = narrowed(self, popup), on.caret
	popup.active = min(popup.is_called and 1 or 0, #popup.items)
	self.changes:wrote("")
	suggest(self, popup.is_called)
end

function Help:choose(index)
	--: is(index, Number)
	local popup, on, name = self.popup, self.on, self.o.name
	local item = popup and popup.items[index]
	if not popup or not item then return end
	local all, own = {}, true --: is(all, List(helpers.TextChange))
	for i, one in ipairs(item.changes) do
		all[i] = one
		own = own and one.name == name
	end
	self:close_popup()
	if not on.can_change then return end
	local elsewhere = self.o.elsewhere
	if not own then
		if elsewhere then elsewhere(all) end
		return
	end
	table.sort(all, function(a, b) return a.from_byte < b.from_byte end)
	local parts, caret, by, ends = {}, on.caret, 0, 0 --: is(parts, List(edits.Part))
	local at = caret
	for i, one in ipairs(all) do
		if one.from_byte < ends or one.to_byte > on:length() then return end
		parts[i] = { pos = one.from_byte, removed = on:between(one.from_byte, one.to_byte), inserted = one.text }
		ends = one.to_byte
		-- Behind what was put in where the caret is.
		if one.from_byte <= at and at <= one.to_byte then caret = one.from_byte + by + #one.text elseif one.to_byte < at then caret = caret + #one.text - (one.to_byte - one.from_byte) end
		by = by + #one.text - (one.to_byte - one.from_byte)
	end
	local after = { anchor = caret, caret = caret } --: is(after, edits.Selection)
	if #parts > 0 then on:change(parts, popup.kind == "completion" and "completion" or "fix", { after }) end
	self.o.told()
end

function Help:says()
	self.changes:read("")
	local popup = self.popup
	if not popup then return "" end
	local active, count, out = popup.items[popup.active], #popup.items, {} --: is(out, List(String))
	if active then return active.label .. ", " .. popup.active .. " of " .. count .. (active.about and ". " .. plain(active.about) or "") end
	for i, one in ipairs(popup.texts) do out[i] = said(one) end
	if popup.kind == "completion" then out[#out + 1] = count == 1 and "1 suggestion" or count .. " suggestions" end
	return table.concat(out, ". ")
end
--: is_function(Help.says, { Help }, { String })

-- Keys and the pointer -----------------------------------------------------------------------

function Help:takes(e)
	--: is(e, Key)
	local popup = self.popup
	if not popup or e.ctrl or e.alt or e.super or e.shift then return false end
	if e.key == "escape" then return true end
	if not popup.has_keys or #popup.items == 0 then return false end
	if e.key == "enter" or e.key == "tab" then return popup.active > 0 end
	return e.key == "up" or e.key == "down" or e.key == "page_up" or e.key == "page_down"
end
--: is_function(Help.takes, { Help, Key }, { Boolean })

function Help:key(e)
	--: is(e, Key)
	local popup = self.popup
	if not popup or not self:takes(e) then return false end
	local count, active, key = #popup.items, popup.active, e.key
	if key == "escape" then self:close_popup()
	elseif key == "enter" or key == "tab" then self:choose(active)
	else
		if key == "down" then active = active % count + 1 elseif key == "up" then active = active <= 1 and count or active - 1
		elseif key == "page_down" then active = min(count, max(active, 1) + PAGE) else active = max(1, active - PAGE) end
		popup.active = active
		self.changes:wrote("")
	end
	return true
end
--: is_function(Help.key, { Help, Key }, { Boolean })

local function later(self, ms, f)
	--: is(self, Help); is(ms, Number); is(f, Function({}, {}))
	local moves = self.moves
	self.o.tools.wake(function() if self.moves == moves then f() end end, self.o.tools.now_ms() + ms)
end
--: is_function(later, { Help, Number, Function({}, {}) }, {})

function Help:hover(at, text)
	--: is(at, Optional(Number)); is(text, Optional(String))
	if at == self.hovered then return end
	self.hovered, self.moves = at, self.moves + 1
	local popup = self.popup
	if popup and not popup.by_pointer or popup and at and at >= popup.at and at <= popup.to then return end
	if popup then later(self, LEAVE_MS, function() if not self.is_held then self:close_popup() end end) end
	if not at or not text and not self.helped:has_any() then return end
	later(self, HOVER_MS, function()
		local now, wants = self.popup, self.o.wants()
		if now and not now.by_pointer or self.is_held then return end
		if text then
			self:close_popup()
			local own = { kind = "about", at = at, to = at, texts = { { kind = nil, text = text } }, items = {}, active = 0, has_keys = false, caret = self.on.caret, is_called = false, by_pointer = true } --: is(own, Popup)
			return show(self, own)
		end
		if wants.explanations or #self:marks(at, at) > 0 then show_about(self, at, true, wants.explanations) end
	end)
end

function Help:hold(is_held)
	--: is(is_held, Boolean)
	self.is_held, self.moves, self.hovered = is_held, self.moves + 1, nil
	local popup = self.popup
	if not is_held and popup and popup.by_pointer then later(self, LEAVE_MS, function() self:close_popup() end) end
end

function Help:close()
	self.stop()
	self.moves, self.popup = self.moves + 1, nil
	self.unfollow()
	self.helped:close()
end

M.Help = Help

return M
