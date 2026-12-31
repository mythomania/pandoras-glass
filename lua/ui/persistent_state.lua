-- State that only belongs to the UI, by name: selections, scroll positions, unfinished input, focus. It's stored separately from
-- the elements, so it's independent of whether they currently exist.
--
--   kept.new(saved) -> kept; saved: a previous result of out(), or nil
--   kept:out() -> everything as plain data: tables, strings, numbers and booleans, so that the caller can
--     save it. Doesn't include passwords. kept:out(true): without the fields, whose texts can be long
--   kept:choice(name), kept:place(name), kept:plane(name), kept:field(name, options): always the same object for a name; created on first use
--   kept:hear(heard): heard(name, how, edit, field): called for each edit in a field, as in text.edit, for recording it. Not called for passwords
--   kept:stroke(how): one gesture changes several things, which are one change to the person who makes it (ui.input, "Painting a value"). how: "begins"; then "ends", or "gives up": it's to be as
--     before. The fields take what is done to their texts from "begins" on as one edit, which is one undo step, and undo it at "gives up"; what that doesn't put back, the caller does afterwards.
--     Only texts are told: nothing else that can be painted has undo steps yet
--   kept:state() -> the current state (ui.interaction_state), which isn't saved
--   kept:asking() -> for lists, selects and menus (ui.item_queries); shared by all names
--   kept:timers() -> the timers (ui.timer); shared by all names
--   kept:under(name) -> kept: the same store, with this prefix for every name
--   kept:guest(is_quiet) -> what elements.Part has as `guest`, for a UI with this kept inside another one
--   kept:forget(name): resets what was stored under this name, or under names inside it
--
-- To show the same state in another UI, use the same names. It then shares the selection and position.
-- For a second, independent view, use kept:under("second"). Only the program can know which one is wanted.
local asking = require("ui.item_queries")
local choices = require("ui.choice")

local edits = require("text.edit")
local elements = require("ui.elements")
local fields = require("ui.text_field")
local planes = require("ui.zoomable_plane")
local spots = require("ui.scroll_position")
local states = require("ui.interaction_state")
local texts = require("unicode.text_operations")
local timers = require("ui.timer")

local M = {}

-- The path of the focused element; by_key: it got the focus by Tab, so a focus indicator is shown.
--: Focus = { path = String, is_focused_by_keyboard = Boolean }
--: UiStateSnapshot = {
--:   choices = Map(String, choices.Saved), scroll_positions = Map(String, spots.ScrollAnchor),
--:   fields = Map(String, fields.SavedFieldState), focus = Map(String, Focus), planes = Optional(Map(String, planes.Saved)),
--: }

-- saved: loaded state that hasn't been used yet.
-- waiting: the same for planes.
--: Store = {
--:   planes = Map(String, planes.Plane), waiting = Map(String, planes.Saved), asking = asking.Asking, timers = timers.Timers,
--:   saved = UiStateSnapshot, choices = Map(String, choices.Choice), places = Map(String, spots.Place), fields = Map(String, fields.Field),
--:   focus = Map(String, Focus), states = Map(String, states.State), heard = Optional(Heard),
--: }
--: Heard = Function({ String, String, edits.Edit, fields.Field }, {})

local Kept = {}
Kept.__index = Kept

local function empty()
	local by_choice, by_place, by_field, by_focus = {}, {}, {}, {}
	--: is(by_choice, Map(String, choices.Saved))
	--: is(by_place, Map(String, spots.ScrollAnchor))
	--: is(by_field, Map(String, fields.SavedFieldState))
	--: is(by_focus, Map(String, Focus))
	local saved = { choices = by_choice, scroll_positions = by_place, fields = by_field, focus = by_focus }
	--: is(saved, UiStateSnapshot)
	return saved
end

function M.new(saved)
	--: is(saved, Optional(UiStateSnapshot))
	--: returns(Kept)
	local waiting, by_choice, by_place, by_field, by_focus, by_window, by_plane, of_planes = empty(), {}, {}, {}, {}, {}, {}, {}
	--: is(by_plane, Map(String, planes.Plane))
	--: is(of_planes, Map(String, planes.Saved))
	--: is(by_window, Map(String, states.State))
	--: is(by_choice, Map(String, choices.Choice))
	--: is(by_place, Map(String, spots.Place))
	--: is(by_field, Map(String, fields.Field))
	--: is(by_focus, Map(String, Focus))
	if saved then
		for name, value in pairs(saved.choices) do waiting.choices[name] = value end
		for name, value in pairs(saved.scroll_positions) do waiting.scroll_positions[name] = value end
		for name, value in pairs(saved.fields) do waiting.fields[name] = value end
		for name, value in pairs(saved.focus) do by_focus[name] = value end
		for name, value in pairs(saved.planes or {}) do of_planes[name] = value end
	end
	local store = { planes = by_plane, waiting = of_planes, asking = asking.new(), timers = timers.new(), saved = waiting, choices = by_choice, places = by_place, fields = by_field, focus = by_focus, states = by_window }
	--: is(store, Store)
	return setmetatable({ store = store, inside = "" }, Kept)
end

function Kept:get_scoped_state(name)
	--: is(name, String)
	--: returns(Kept)
	return setmetatable({ store = self.store, inside = self.inside .. name .. "/" }, Kept)
end

function Kept:choice(name)
	--: is(name, String)
	--: returns(choices.Choice)
	local store = self.store
	name = self.inside .. name
	local choice = store.choices[name]
	if not choice then
		choice = choices.new(store.saved.choices[name])
		store.choices[name], store.saved.choices[name] = choice, nil
	end
	return choice
end

function Kept:get_scroll_position(name)
	--: is(name, String)
	--: returns(spots.Place)
	local store = self.store
	name = self.inside .. name
	local place = store.places[name]
	if not place then
		place = spots.new(store.saved.scroll_positions[name])
		store.places[name], store.saved.scroll_positions[name] = place, nil
	end
	return place
end

-- Has to be called when a view is removed. Its position is only kept if it isn't at the start.
function Kept:release_scroll_position(name)
	--: is(name, String)
	--: returns()
	name = self.inside .. name
	local place = self.store.places[name]
	if place and place:at_start() then self.store.places[name] = nil end
end

function Kept:plane(name)
	--: is(name, String)
	--: returns(planes.Plane)
	local store = self.store
	name = self.inside .. name
	local plane = store.planes[name]
	if not plane then
		plane = planes.new(store.waiting[name])
		store.planes[name], store.waiting[name] = plane, nil
	end
	return plane
end

-- options.text is only used if there's no stored text. The callbacks of the last caller are used, so that a field
-- can be continued in another UI.
function Kept:field(name, options, beside)
	--: is(beside, Optional(fields.Field))
	--: is(name, String)
	--: is(options, fields.Options)
	--: returns(fields.Field)
	local store = self.store
	name = self.inside .. name
	local field = store.fields[name]
	if not field then
		field = fields.new(options, not beside and store.saved.fields[name] or nil, beside)
		if not options.password then
			local own = field
			own.edited_text.on_edit_history_changed = function(how, edit)
				local heard = store.heard
				if heard then heard(name, how, edit, own) end
			end
		end
		store.fields[name], store.saved.fields[name] = field, nil
	else
		field:adopt(options)
	end
	return field
end

function Kept:set_field_edit_callback(heard)
	--: is(heard, Heard)
	--: returns()
	self.store.heard = heard
end

function Kept:stroke(how)
	--: is(how, String)
	--: returns()
	for _, field in pairs(self.store.fields) do field.edited_text:together(how == "begins", how == "gives up") end
end

function Kept:state()
	local all = self.store.states
	local state = all[self.inside] or states.new()
	all[self.inside] = state
	return state
end

function Kept:get_item_queries() return self.store.asking end

function Kept:timers() return self.store.timers end

function Kept:guest(is_quiet)
	--: is(is_quiet, Boolean)
	--: returns(elements.NestedUiContext)
	local own = self
	return { stroke = function(how) own:stroke(how) end, part_path = nil, is_quiet = is_quiet, place = function(name) return own:get_scroll_position(name) end, let_go = function(name) own:release_scroll_position(name) end, state = own:state(), timers = own:timers(), asking = own:get_item_queries() }
end

-- The focus, or nil.
function Kept:focus() return self.store.focus[self.inside] end

function Kept:set_focus(path, by_key)
	--: is(path, Optional(String))
	--: is(by_key, Boolean)
	--: returns()
	local focus = path and { path = path, is_focused_by_keyboard = by_key } or nil
	--: is(focus, Optional(Focus))
	self.store.focus[self.inside] = focus
end

local function forget_in(map, name)
	--: is(name, String)
	--: returns()
	local gone = {}
	--: is(gone, List(String))
	for other in pairs(map) do
		if other == name or texts.starts(other, name .. "/") then gone[#gone + 1] = other end
	end
	for _, other in ipairs(gone) do map[other] = nil end
end

function Kept:forget(name)
	--: is(name, String)
	--: returns()
	name = self.inside .. name
	local store = self.store
	forget_in(store.choices, name)
	forget_in(store.places, name)
	forget_in(store.fields, name)
	forget_in(store.focus, name)
	forget_in(store.states, name)
	forget_in(store.planes, name)
	forget_in(store.waiting, name)
	forget_in(store.saved.choices, name)
	forget_in(store.saved.scroll_positions, name)
	forget_in(store.saved.fields, name)
end

function Kept:create_snapshot(is_without_fields)
	--: is(is_without_fields, Optional(Boolean))
	--: returns(UiStateSnapshot)
	local store, out, seen, any = self.store, empty(), {}, false
	--: is(seen, Map(String, planes.Saved))
	for name, value in pairs(store.waiting) do seen[name], any = value, true end
	for name, plane in pairs(store.planes) do
		if plane.fits ~= "whole" then seen[name], any = plane:out(), true end
	end
	if any then out.planes = seen end
	for name, value in pairs(store.saved.choices) do out.choices[name] = value end
	for name, value in pairs(store.saved.scroll_positions) do out.scroll_positions[name] = value end
	if not is_without_fields then
		for name, value in pairs(store.saved.fields) do out.fields[name] = value end
		for name, field in pairs(store.fields) do out.fields[name] = field:out() end
	end
	for name, choice in pairs(store.choices) do
		if choice.active or choice.count > 0 then out.choices[name] = choice:out() end
	end
	for name, place in pairs(store.places) do
		if not place:at_start() then out.scroll_positions[name] = place:get_scroll_anchor() end
	end
	for name, focus in pairs(store.focus) do out.focus[name] = { path = focus.path, is_focused_by_keyboard = focus.is_focused_by_keyboard } end
	return out
end

M.Kept = Kept

return M
