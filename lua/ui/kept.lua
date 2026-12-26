-- What belongs only to the UI, by name: which items are chosen, where views stand, half-typed texts, the focus. It isn't in
-- the elements, so it doesn't matter whether these are there.
--
--   kept.new(saved) -> kept; saved: what out() gave some time, or nil
--   kept:out() -> all of it as plain data: tables, strings, numbers and booleans. Whether that is written somewhere is up
--     to whoever asks. Texts of passwords aren't in it.
--   kept:choice(name), kept:place(name), kept:plane(name), kept:field(name, options): always the same one for a name; made when first asked for
--   kept:hear(heard): heard(name, how, edit, field): what was done in that field, as text.edit tells it, for whoever writes that down. Never of a password
--   kept:state() -> what is so at the moment (ui.state), which isn't kept for the next start
--   kept:asking() -> what lists, selects and menus ask with (ui.asking); one for all names
--   kept:timers() -> what happens after some time (ui.timer); one for all names
--   kept:under(name) -> kept: the same store, where every name means another one
--   kept:forget(name): what was kept under this name, or under names inside it, begins anew
--
-- Showing the same in another form: give the other UI the same names. It has what is chosen and where one was.
-- A second view of the same: kept:under("second"), which starts fresh. Which one is meant, only the program knows.
local asking = require("ui.asking")
local choices = require("ui.choice")

local edits = require("text.edit")
local fields = require("ui.field")
local planes = require("ui.plane")
local spots = require("ui.place")
local states = require("ui.state")
local texts = require("unicode.texts")
local timers = require("ui.timer")

local M = {}

-- The element that has the focus, by its path; by_key: it came there by Tab, so that is shown.
--: Focus = { path = String, by_key = Boolean }
--: Saved = { choices = Map(String, choices.Saved), places = Map(String, spots.At), fields = Map(String, fields.Saved), focus = Map(String, Focus), planes = Optional(Map(String, planes.Saved)) }

-- saved: what nobody has asked for yet since the start.
-- waiting: the same of planes.
--: Store = { planes = Map(String, planes.Plane), waiting = Map(String, planes.Saved), asking = asking.Asking, timers = timers.Timers, saved = Saved, choices = Map(String, choices.Choice), places = Map(String, spots.Place), fields = Map(String, fields.Field), focus = Map(String, Focus), states = Map(String, states.State), heard = Optional(Heard) }
--: Heard = Function({ String, String, edits.Edit, fields.Field }, {})

local Kept = {}
Kept.__index = Kept

local function empty()
	local by_choice, by_place, by_field, by_focus = {}, {}, {}, {}
	--: is(by_choice, Map(String, choices.Saved))
	--: is(by_place, Map(String, spots.At))
	--: is(by_field, Map(String, fields.Saved))
	--: is(by_focus, Map(String, Focus))
	local saved = { choices = by_choice, places = by_place, fields = by_field, focus = by_focus }
	--: is(saved, Saved)
	return saved
end

function M.new(saved)
	--: is(saved, Optional(Saved))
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
		for name, value in pairs(saved.places) do waiting.places[name] = value end
		for name, value in pairs(saved.fields) do waiting.fields[name] = value end
		for name, value in pairs(saved.focus) do by_focus[name] = value end
		for name, value in pairs(saved.planes or {}) do of_planes[name] = value end
	end
	local store = { planes = by_plane, waiting = of_planes, asking = asking.new(), timers = timers.new(), saved = waiting, choices = by_choice, places = by_place, fields = by_field, focus = by_focus, states = by_window }
	--: is(store, Store)
	return setmetatable({ store = store, inside = "" }, Kept)
end

function Kept:under(name)
	--: is(name, String)
	return setmetatable({ store = self.store, inside = self.inside .. name .. "/" }, Kept)
end

function Kept:choice(name)
	--: is(name, String)
	local store = self.store
	name = self.inside .. name
	local choice = store.choices[name]
	if not choice then
		choice = choices.new(store.saved.choices[name])
		store.choices[name], store.saved.choices[name] = choice, nil
	end
	return choice
end

function Kept:place(name)
	--: is(name, String)
	local store = self.store
	name = self.inside .. name
	local place = store.places[name]
	if not place then
		place = spots.new(store.saved.places[name])
		store.places[name], store.saved.places[name] = place, nil
	end
	return place
end

-- The view is gone; where it stood is only worth keeping if that isn't the start.
function Kept:let_go(name)
	--: is(name, String)
	name = self.inside .. name
	local place = self.store.places[name]
	if place and place:at_start() then self.store.places[name] = nil end
end

function Kept:plane(name)
	--: is(name, String)
	local store = self.store
	name = self.inside .. name
	local plane = store.planes[name]
	if not plane then
		plane = planes.new(store.waiting[name])
		store.planes[name], store.waiting[name] = plane, nil
	end
	return plane
end

-- options.text counts only if there is none kept. Whoever asks last says who hears of changes, so a field
-- goes on in another form of the same UI.
function Kept:field(name, options)
	--: is(name, String)
	--: is(options, fields.Options)
	local store = self.store
	name = self.inside .. name
	local field = store.fields[name]
	if not field then
		field = fields.new(options, store.saved.fields[name])
		if not options.password then
			local own = field
			own.on.heard = function(how, edit)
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

function Kept:hear(heard)
	--: is(heard, Heard)
	self.store.heard = heard
end

function Kept:state()
	local all = self.store.states
	local state = all[self.inside] or states.new()
	all[self.inside] = state
	return state
end

function Kept:asking() return self.store.asking end

function Kept:timers() return self.store.timers end

-- Who has the focus, or nil.
function Kept:focus() return self.store.focus[self.inside] end

function Kept:set_focus(path, by_key)
	--: is(path, Optional(String))
	--: is(by_key, Boolean)
	local focus = path and { path = path, by_key = by_key } or nil
	--: is(focus, Optional(Focus))
	self.store.focus[self.inside] = focus
end

local function forget_in(map, name)
	--: is(name, String)
	local gone = {}
	--: is(gone, List(String))
	for other in pairs(map) do
		if other == name or texts.starts(other, name .. "/") then gone[#gone + 1] = other end
	end
	for _, other in ipairs(gone) do map[other] = nil end
end

function Kept:forget(name)
	--: is(name, String)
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
	forget_in(store.saved.places, name)
	forget_in(store.saved.fields, name)
end

function Kept:out()
	local store, out, seen, any = self.store, empty(), {}, false
	--: is(seen, Map(String, planes.Saved))
	for name, value in pairs(store.waiting) do seen[name], any = value, true end
	for name, plane in pairs(store.planes) do
		if plane.fits ~= "whole" then seen[name], any = plane:out(), true end
	end
	if any then out.planes = seen end
	for name, value in pairs(store.saved.choices) do out.choices[name] = value end
	for name, value in pairs(store.saved.places) do out.places[name] = value end
	for name, value in pairs(store.saved.fields) do out.fields[name] = value end
	for name, choice in pairs(store.choices) do
		if choice.active or choice.count > 0 then out.choices[name] = choice:out() end
	end
	for name, place in pairs(store.places) do
		if not place:at_start() then out.places[name] = place:out() end
	end
	for name, field in pairs(store.fields) do out.fields[name] = field:out() end
	for name, focus in pairs(store.focus) do out.focus[name] = { path = focus.path, by_key = focus.by_key } end
	return out
end

M.Kept = Kept

return M
