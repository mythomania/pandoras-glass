-- Help while typing in a field (ui.text_field): marked problems, suggestions for how it goes on, and explanations, from any number of Helpers (writing.language_assistant). This is its state and what the keys do;
-- ui.help_popup shows the popup, and ui.element_tree the marks.
--
--   field_help.new({ on, tools, name, wants, say, told, visit }) -> help, for ui.text_field's help_with. on: the text (text.edit). name: what the Helpers call it, as in their changes. wants(): the settings now
--     say(text): tells the user. told(): the marks or the popup have changed
--     elsewhere(changes): makes changes in several files, which the user sees first; nil: such changes aren't offered. They have the paths of other files as names, if the folder of the Helper is known
--     visit(spots, title): goes to the only TextSpot, or lets the user choose one of several; nil: only what is in this text can be gone to
--   help:add(helper, name, folder, waits) -> remove(). name: what this Helper calls the text; nil: as all do. The rest is as writing.assisted_text's, as is help:ask_again(helper)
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
local changes = require("object_store.change_tracking")
local edits = require("text.edit")
local helped = require("writing.assisted_text")
local helpers = require("writing.language_assistant")
local pieces = require("text.piece_tree")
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
--: Options = {
--:   edited_text = edits.Text, event_loop = results.EventLoop, name = String, get_help_settings = Function({}, { Wants }),
--:   show_message = Function({ String }, {}), on_help_changed = Function({}, {}),
--:   review_multi_file_changes = Optional(Function({ List(helpers.TextChange) }, {})),
--:   visit = Optional(Function({ List(TextSpot), String }, {})),
--: }
-- A place that somebody can go to. spot_path: of its file; nil: it's in this text
--: TextSpot = { spot_path = Optional(String), spot_place = helpers.TextPlace }
-- kind: of a problem, else nil.
--: Said = { kind = Optional(helpers.ProblemKind), text = String }
--: Item = { label = String, about = Optional(String), changes = List(helpers.TextChange) }
--: PopupKind = OneOf("completion", "fixes", "about")
-- to: the end of what it's about. caret: where the caret was when it was opened, or after the last typed letter. is_called: the user asked for it with a command. by_pointer: it belongs to the pointer and not to the caret.
--: Popup = {
--:   kind = PopupKind, at = Number, texts = List(Said), items = List(Item), active = Number, has_keys = Boolean, caret = Number,
--:   is_called = Boolean, by_pointer = Boolean, to = Number,
--: }
-- As ui.control's Key.
--: Key = { key_name = Optional(String), is_shift_pressed = Boolean, is_ctrl_pressed = Boolean, is_alt_pressed = Boolean, is_super_pressed = Boolean }

-- Not only the color says what kind of problem it is.
local KINDS = { mistake = "Error", doubt = "Warning", hint = "Hint" } --: is(KINDS, Map(String, String))
-- An explanation is cut after so many bytes.
local MOST = 1200

local function plain(text)
	--: is(text, String)
	--: returns(String)
	return short_markdown.plain(text, MOST)
end

-- Only an explanation is Markdown: the message of a problem can have a "*" or "_" that means itself.
local function said(one)
	--: is(one, Said)
	--: returns(String)
	local kind = KINDS[one.kind or ""]
	if not kind then return plain(one.text) end
	return kind .. ": " .. short_markdown.truncate(one.text:gsub("^%s+", ""):gsub("%s+$", ""), MOST)
end
M.plain, M.format_popup_text, M.MOST = plain, said, MOST

local Help = {}
Help.__index = Help

local function nothing() end

function M.new(o)
	--: is(o, Options)
	--: returns(Help)
	local on, told = o.edited_text, o.on_help_changed
	local all = helped.new({ event_loop = o.event_loop, content = function() return on.content end, on_problems_changed = told })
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
			for _, change in ipairs(item.changes) do
				if change.name ~= o.name or change.to_byte < from then continue end
				if change.from_byte >= to and change.from_byte > from then change.from_byte, change.to_byte = change.from_byte + by, change.to_byte + by
				elseif change.from_byte <= from and change.to_byte >= to then change.to_byte = change.to_byte + by
				else is_lost = true end
			end
		end
		if open.at >= to and open.at > from then open.at = open.at + by end
		if is_lost or open.kind ~= "completion" then self:close_popup() end
	end)
	return self
end

function Help:add_helper(helper, name, folder, waits)
	--: is(helper, helpers.LanguageAssistant); is(name, Optional(String)); is(folder, Optional(String)); is(waits, Optional(Boolean))
	--: returns(Function({}, {}))
	local remove = self.helped:add_assistant(helper, name or self.o.name, folder, waits)
	if self.on.can_change then self.helped:need() end
	-- What can be done may be another now.
	self.o.on_help_changed()
	return remove
end

function Help:ask_again(helper)
	--: is(helper, Optional(helpers.LanguageAssistant))
	--: returns()
	self.helped:ask_again(helper)
end

function Help:edits() self.helped:need() end

-- The same changes, with the names that hold for all Helpers: of this text its own, and of others their paths.
local function renamed(self, all, by)
	--: is(self, Help); is(all, List(helpers.TextChange)); is(by, helped.Line)
	--: returns(List(helpers.TextChange))
	local text_changes = {} --: is(text_changes, List(helpers.TextChange))
	for i, text_change in ipairs(all) do
		text_changes[i] = { name = text_change.name == by.name and self.o.name or (by.helper_folder or "") .. "/" .. text_change.name, from_byte = text_change.from_byte, to_byte = text_change.to_byte, text = text_change.text }
	end
	return text_changes
end

function Help:marks(from, to)
	--: is(from, Number); is(to, Number)
	--: returns(List(helped.LocatedProblem))
	if not self.o.get_help_settings().problems then return {} end
	return self.helped:problems_between(from, to)
end

function Help:can(what)
	--: is(what, String)
	--: returns(Boolean)
	if not self.helped:has_assistants() then return false end
	if what == "problems" then return self.o.get_help_settings().problems end
	if what == "definitions" or what == "uses" then
		return self.helped:can(function(text)
			--: is(text, helpers.OpenText)
			return (what == "uses" and text.find_uses or what == "definitions" and text.find_definitions) ~= nil
		end)
	end
	return self.on.can_change or what == "explain"
end

local function show(self, popup)
	--: is(self, Help); is(popup, Optional(Popup))
	--: returns()
	if not popup and not self.popup then return end
	self.popup = popup
	self.changes:record_change("")
	self.o.on_help_changed()
end

function Help:close_popup()
	self.stop()
	self.stop, self.is_held = nothing, false
	show(self, nil)
end

-- Problems -----------------------------------------------------------------------------------

local function said_of(located_problems)
	--: is(located_problems, List(helped.LocatedProblem))
	--: returns(List(Said))
	local out = {} --: is(out, List(Said))
	for i, located_problem in ipairs(located_problems) do out[i] = { kind = located_problem.problem.diagnostic_severity, text = located_problem.problem.message } end
	return out
end

-- Whether all of these changes can be made from here.
local function can_make(self, all)
	--: is(self, Help); is(all, List(helpers.TextChange))
	--: returns(Boolean)
	if self.o.review_multi_file_changes then return true end
	for _, text_change in ipairs(all) do if text_change.name ~= self.o.name then return false end end
	return true
end

-- told: the fixes for what is wrong at this place, once they are known.
local function find_fixes(self, at, callback)
	--: is(self, Help); is(at, Number); is(callback, Function({ List(helped.LocatedProblem), List(Item) }, {}))
	--: returns(Function({}, {}))
	local is_over = false
	local running = {} --: is(running, List(results.Operation))
	local stop = self.helped:ask_problems(function()
		local located_problems = self.helped:problems_at(at)
		local left, items = #located_problems, {} --: is(items, List(List(Item)))
		if left == 0 then return callback(located_problems, {}) end
		for i, located_problem in ipairs(located_problems) do
			items[i] = {}
			running[#running + 1] = located_problem.problem.list_fixes(function(result)
				--: is(result, results.Result(List(helpers.Fix)))
				local own = {} --: is(own, List(Item))
				for _, fix in ipairs(result.discriminator == "done" and result.value or {}) do
					local all = renamed(self, fix.changes, located_problem.line)
					if can_make(self, all) then own[#own + 1] = { label = fix.title, about = nil, changes = all } end
				end
				items[i], left = own, left - 1
				if left > 0 or is_over then return end
				is_over = true
				local all = {} --: is(all, List(Item))
				for _, these in ipairs(items) do for _, item in ipairs(these) do all[#all + 1] = item end end
				callback(located_problems, all)
			end)
		end
	end)
	return function()
		is_over = true
		stop()
		for _, operation in ipairs(running) do operation.cancel() end
	end
end

function Help:word_at(at)
	--: is(at, Number)
	--: returns(Number, Number)
	local content = self.on.content
	local begins = max(0, at - LONGEST)
	local before, after = pieces.get_text_range(content, begins, at):match("[%w_\128-\255]*$"), pieces.get_text_range(content, at, min(content.bytes, at + LONGEST)):match("^[%w_\128-\255]*")
	return at - #(before or ""), at + #(after or "")
end

-- What is known about a place: its problems at once, and what the Helpers say about it when that comes.
local function show_about(self, at, by_pointer, with_explanation)
	--: is(self, Help); is(at, Number); is(by_pointer, Boolean); is(with_explanation, Boolean)
	--: returns()
	self:close_popup()
	local located_problems = self:marks(at, at)
	local first, explained, fixes = located_problems[1], {}, {} --: is(explained, List(Said)); is(fixes, List(Item))
	local from, to = self:word_at(at)
	local popup = { kind = "about", at = first and first.from_byte or from, to = first and first.to_byte or to, texts = said_of(located_problems), items = {}, active = 0, has_keys = false, caret = self.on.caret, is_called = not by_pointer, by_pointer = by_pointer } --: is(popup, Popup)
	local function shown_now()
		-- It was closed meanwhile.
		if self.popup ~= popup and #popup.texts > 0 then return end
		local texts = said_of(located_problems)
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
			--: is(text, helpers.OpenText); is(told_one, results.ResultCallback(String))
			local explain = text.explain
			return explain and explain(at, told_one)
		end, function(all, troubles)
			--: is(all, List(helped.HelperAnswer(String))); is(troubles, List(String))
			for _, helper_answer in ipairs(all) do if helper_answer.answer_value:find("%S") then explained[#explained + 1] = { kind = nil, text = helper_answer.answer_value } end end
			shown_now()
			if not by_pointer and #popup.texts == 0 then self.o.show_message(troubles[1] or "No information") end
		end, by_pointer)
	end
	self.stop = function()
		stop_fixes()
		stop_explaining()
	end
end

function Help:next_problem(by)
	--: is(by, Number)
	--: returns()
	self:close_popup()
	local on = self.on
	self.stop = self.helped:ask_problems(function(is_whole)
		local all = self.helped.problems
		local first, last, best = all[1], all[#all], nil --: is(best, Optional(helped.LocatedProblem))
		if not first or not last then return self.o.show_message(self.helped:troubles()[1] or is_whole and "No errors" or "Still checking for errors") end
		for _, located_problem in ipairs(all) do
			if by > 0 and located_problem.from_byte > on.caret then
				best = located_problem
				break
			elseif by < 0 and located_problem.from_byte < on.caret then best = located_problem end
		end
		best = best or by > 0 and first or last
		on:select(best.from_byte, best.from_byte)
		show_about(self, best.from_byte, false, false)
		self.o.on_help_changed()
	end)
end

function Help:explain() show_about(self, self.on.caret, false, true) end

function Help:fix()
	self:close_popup()
	local at, on = self.on.caret, self.on
	self.stop = find_fixes(self, at, function(located_problems, items)
		--: is(located_problems, List(helped.LocatedProblem)); is(items, List(Item))
		local first = located_problems[1]
		if not first then return self.o.show_message("No error here") end
		if #items == 0 then return self.o.show_message("No fixes available") end
		show(self, { kind = "fixes", at = first.from_byte, to = first.to_byte, texts = said_of(located_problems), items = items, active = 1, has_keys = true, caret = on.caret, is_called = true, by_pointer = false })
	end)
end

-- Places -------------------------------------------------------------------------------------

-- find(text, at, told): asks one Helper for places, or nil if it can't. none: said if there are none. title: of the list of several.
local function look_for(self, title, none, find)
	--: is(self, Help); is(title, String); is(none, String)
	--: is(find, Function({ helpers.OpenText, Number, results.ResultCallback(List(helpers.TextPlace)) }, { Optional(results.Operation) }))
	--: returns()
	self:close_popup()
	local on, o, is_over = self.on, self.o, false
	local at, is_said = on.caret, false
	local stop = self.helped:ask(function(text, told_one)
		--: is(text, helpers.OpenText); is(told_one, results.ResultCallback(List(helpers.TextPlace)))
		return find(text, at, told_one)
	end, function(all, troubles)
		--: is(all, List(helped.HelperAnswer(List(helpers.TextPlace)))); is(troubles, List(String))
		is_over = true
		local spots, known = {}, {} --: is(spots, List(TextSpot)); is(known, Set(String))
		for _, helper_answer in ipairs(all) do
			for _, place in ipairs(helper_answer.answer_value) do
				local folder, path = helper_answer.by_line.helper_folder, nil --: is(path, Optional(String))
				if place.name ~= helper_answer.by_line.name then
					if not folder then continue end
					path = folder .. "/" .. place.name
				end
				local key = (path or "") .. "\0" .. place.from_byte
				if known[key] or not path and place.to_byte > on:length() then continue end
				known[key], spots[#spots + 1] = true, { spot_path = path, spot_place = place }
			end
		end
		if #spots == 0 then return o.show_message(troubles[1] or none) end
		if is_said then o.show_message("") end
		local visit, own = o.visit, {} --: is(own, List(TextSpot))
		if visit then return visit(spots, title) end
		for _, one in ipairs(spots) do if not one.spot_path then own[#own + 1] = one end end
		local first = own[1]
		if not first then return o.show_message(none) end
		on:select(first.spot_place.from_byte, first.spot_place.to_byte)
		o.on_help_changed()
	end)
	o.event_loop.schedule(function()
		if is_over then return end
		is_said = true
		o.show_message("Searching…")
	end, o.event_loop.now_ms() + SLOW_MS)
	self.stop = function()
		if is_said and not is_over then o.show_message("") end
		is_over = true
		stop()
	end
end

function Help:go_to_definition()
	look_for(self, "Definitions", "No definition found", function(text, at, callback)
		local find = text.find_definitions
		return find and find(at, callback)
	end)
end

function Help:list_uses()
	look_for(self, "Uses", "No uses found", function(text, at, callback)
		local find = text.find_uses
		return find and find(at, callback)
	end)
end

-- Completing ---------------------------------------------------------------------------------

local function suggest(self, is_called)
	--: is(self, Help); is(is_called, Boolean)
	--: returns()
	self.stop()
	local on = self.on
	local at = on.caret
	self.stop = self.helped:ask(function(text, told_one)
		--: is(text, helpers.OpenText); is(told_one, results.ResultCallback(List(helpers.Completion)))
		local complete = text.complete
		return complete and complete(at, told_one)
	end, function(lists, troubles)
		--: is(lists, List(helped.HelperAnswer(List(helpers.Completion)))); is(troubles, List(String))
		if on.caret ~= at then return end
		local items, begins, known = {}, at, {} --: is(items, List(Item)); is(known, Set(String))
		for _, all in ipairs(lists) do
			for _, completion in ipairs(all.answer_value) do
				local text_changes = renamed(self, completion.changes, all.by_line)
				if known[completion.label] or not can_make(self, text_changes) then continue end
				known[completion.label] = true
				for _, change in ipairs(text_changes) do
					if change.name == self.o.name and change.from_byte <= at and at <= change.to_byte then begins = min(begins, change.from_byte) end
				end
				items[#items + 1] = { label = completion.label, about = completion.explanation, changes = text_changes }
			end
		end
		-- What is there already isn't suggested, unless the user asks.
		local only = #items == 1 and items[1]
		local change = only and only.changes[1]
		if change and not is_called and on:get_text_range(change.from_byte, change.to_byte) == change.text then items = {} end
		if #items == 0 then
			if is_called and not self.popup then self.o.show_message(troubles[1] or "No suggestions") end
			return self:close_popup()
		end
		show(self, { kind = "completion", at = begins, to = at, texts = {}, items = items, active = is_called and 1 or 0, has_keys = true, caret = at, is_called = is_called, by_pointer = false })
	end, not is_called)
end

local function is_single(self)
	--: is(self, Help)
	--: returns(Boolean)
	local on = self.on
	return #on.selected == 1 and on.anchor == on.caret
end

function Help:complete()
	self:close_popup()
	if is_single(self) then suggest(self, true) end
end

function Help:typed(text)
	--: is(text, String)
	--: returns()
	if self.popup or not self.o.get_help_settings().completion or not self.on.can_change or not is_single(self) then return end
	if text:find("^[%w_$\"']$") or text:find("^[\128-\255]") then suggest(self, false) end
end

-- Only what goes on as the word was typed so far.
local function narrowed(self, popup)
	--: is(self, Help); is(popup, Popup)
	--: returns(List(Item))
	local items, on = {}, self.on --: is(items, List(Item))
	local word = pieces.get_text_range(on.content, popup.at, min(on.caret, popup.at + LONGEST)):gsub("^[\"']", ""):lower()
	for _, item in ipairs(popup.items) do if item.label:sub(1, #word):lower() == word then items[#items + 1] = item end end
	return items
end

function Help:touched()
	local popup, on, was_edited = self.popup, self.on, self.is_edited
	self.is_edited = false
	if not popup or popup.by_pointer and not was_edited then return end
	if not was_edited and popup.caret == on.caret and is_single(self) then return end
	if popup.kind ~= "completion" or not was_edited or not is_single(self) or on.caret <= popup.at and not popup.is_called or on.caret < popup.at then return self:close_popup() end
	popup.items, popup.caret = narrowed(self, popup), on.caret
	popup.active = min(popup.is_called and 1 or 0, #popup.items)
	self.changes:record_change("")
	suggest(self, popup.is_called)
end

function Help:choose(index)
	--: is(index, Number)
	--: returns()
	local popup, on, name = self.popup, self.on, self.o.name
	local item = popup and popup.items[index]
	if not popup or not item then return end
	local all, own = {}, true --: is(all, List(helpers.TextChange))
	for i, change in ipairs(item.changes) do
		all[i] = change
		own = own and change.name == name
	end
	self:close_popup()
	if not on.can_change then return end
	local elsewhere = self.o.review_multi_file_changes
	if not own then
		if elsewhere then elsewhere(all) end
		return
	end
	table.sort(all, function(a, b) return a.from_byte < b.from_byte end)
	local parts, caret, by, ends = {}, on.caret, 0, 0 --: is(parts, List(edits.TextReplacement))
	local at = caret
	for i, text_change in ipairs(all) do
		if text_change.from_byte < ends or text_change.to_byte > on:length() then return end
		parts[i] = { pos = text_change.from_byte, removed = on:get_text_range(text_change.from_byte, text_change.to_byte), inserted = text_change.text }
		ends = text_change.to_byte
		-- Behind what was put in where the caret is.
		if text_change.from_byte <= at and at <= text_change.to_byte then caret = text_change.from_byte + by + #text_change.text elseif text_change.to_byte < at then caret = caret + #text_change.text - (text_change.to_byte - text_change.from_byte) end
		by = by + #text_change.text - (text_change.to_byte - text_change.from_byte)
	end
	local after = { anchor = caret, caret = caret } --: is(after, edits.Selection)
	if #parts > 0 then on:change(parts, popup.kind == "completion" and "completion" or "fix", { after }) end
	self.o.on_help_changed()
end

function Help:says()
	--: returns(String)
	self.changes:read("")
	local popup = self.popup
	if not popup then return "" end
	local active, count, parts = popup.items[popup.active], #popup.items, {} --: is(parts, List(String))
	if active then return active.label .. ", " .. popup.active .. " of " .. count .. (active.about and ". " .. plain(active.about) or "") end
	for i, text in ipairs(popup.texts) do parts[i] = said(text) end
	if popup.kind == "completion" then parts[#parts + 1] = count == 1 and "1 suggestion" or count .. " suggestions" end
	return table.concat(parts, ". ")
end

-- Keys and the pointer -----------------------------------------------------------------------

function Help:takes(e)
	--: is(e, Key)
	--: returns(Boolean)
	local popup = self.popup
	if not popup or e.is_ctrl_pressed or e.is_alt_pressed or e.is_super_pressed or e.is_shift_pressed then return false end
	if e.key_name == "escape" then return true end
	if not popup.has_keys or #popup.items == 0 then return false end
	if e.key_name == "enter" or e.key_name == "tab" then return popup.active > 0 end
	return e.key_name == "up" or e.key_name == "down" or e.key_name == "page_up" or e.key_name == "page_down"
end

function Help:key(e)
	--: is(e, Key)
	--: returns(Boolean)
	local popup = self.popup
	if not popup or not self:takes(e) then return false end
	local count, active, key = #popup.items, popup.active, e.key_name
	if key == "escape" then self:close_popup()
	elseif key == "enter" or key == "tab" then self:choose(active)
	else
		if key == "down" then active = active % count + 1 elseif key == "up" then active = active <= 1 and count or active - 1
		elseif key == "page_down" then active = min(count, max(active, 1) + PAGE) else active = max(1, active - PAGE) end
		popup.active = active
		self.changes:record_change("")
	end
	return true
end

local function later(self, ms, f)
	--: is(self, Help); is(ms, Number); is(f, Function({}, {}))
	--: returns()
	local moves = self.moves
	self.o.event_loop.schedule(function() if self.moves == moves then f() end end, self.o.event_loop.now_ms() + ms)
end

function Help:hover(at, text)
	--: is(at, Optional(Number)); is(text, Optional(String))
	--: returns()
	if at == self.hovered then return end
	self.hovered, self.moves = at, self.moves + 1
	local popup = self.popup
	if popup and not popup.by_pointer or popup and at and at >= popup.at and at <= popup.to then return end
	if popup then later(self, LEAVE_MS, function() if not self.is_held then self:close_popup() end end) end
	if not at or not text and not self.helped:has_assistants() then return end
	later(self, HOVER_MS, function()
		local now, wants = self.popup, self.o.get_help_settings()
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
	--: returns()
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
