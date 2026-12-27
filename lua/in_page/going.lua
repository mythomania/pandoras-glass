-- From place to place in one window of a page (everything.travel), and what the page's address is after each step.
-- Each step is one of the browser's history, so its Back and Forward do what the window's do if that is where they lead. The window's own Back and Forward add no step there.
--
--   going.new(options) -> Going
--     open(at, told, how): opens what is at that address, as in_page.program does. go(at): the same in a window of its own, as a step of the browser's history. kept(at): what the page kept of the thing there, or nil
--     quietly(own, is_quiet): its view closes without the person closing a window. is_removed(at): it's in the trash, which has no folder above
--     name_of(at): what the thing there is called. link_to(at): the page's address for it. wanted(): the address of what the page's address names now
--     shows(at): whether a window shows it. is_open(own): whether that is still a window. is_alone(own): its window has no other tab
--   Going: travel: thing_window's
--     from(at, window) -> whether the thing there goes on in that window, or is opened from it as from a folder: it is one that shows a place, and no window shows the thing yet
--     back_to(at, window) -> whether the window's Back or Forward leads there, and it goes there: for the browser's own Back and Forward
--     restore(own, state): the window has the Back and Forward that this state of an earlier one has
local browsers = require("web.browser")
local described = require("web.described")
local json = require("web.json")
local presentations = require("everything.presentation")
local reaching = require("everything.reach")
local thing = require("everything.thing")
local thing_windows = require("everything.thing_window")
local travels = require("everything.travel")
local visits = require("everything.visits")

local M = {}

--: local Json = json.Json
--: local Own = thing_windows.Own
-- How something is opened that isn't simply shown in a window of its own. state: what it's opened with, instead of what the page kept of it. into, from: the presentation of the window `from`, which shows it from now on (Own.again_here)
-- wanted: thing_window's; with `apart`, only what is shown as a place goes into `into`. is_back: it gets the Back and Forward that its window had. is_again: a place gets another window if one shows it already
--: How = {
--:   state = Optional(Json),
--:   into = Optional(presentations.Presentation),
--:   from = Optional(Own),
--:   wanted = Optional(thing_windows.Wanted),
--:   is_back = Optional(Boolean),
--:   is_again = Optional(Boolean),
--: }
--: Options = {
--:   browser = browsers.Window,
--:   reach = reaching.Reach,
--:   types = described.Types,
--:   open = Function({ String, Function({ Optional(Own), String }, {}), How }, {}),
--:   go = Function({ String }, {}),
--:   kept = Function({ String }, { Optional(Json) }),
--:   quietly = Function({ Own, Boolean }, {}),
--:   is_removed = Function({ String }, { Boolean }),
--:   name_of = Function({ String }, { String }),
--:   link_to = Function({ String }, { String }),
--:   wanted = Function({}, { String }),
--:   shows = Function({ String }, { Boolean }),
--:   is_open = Function({ Own }, { Boolean }),
--:   is_alone = Function({ Own }, { Boolean }),
--: }
--: Going = {
--:   travel = thing_windows.Travel,
--:   from = Function({ String, Optional(Own) }, { Boolean }),
--:   back_to = Function({ String, Optional(Own) }, { Boolean }),
--:   restore = Function({ Own, Optional(Json) }, {}),
--: }

function M.new(o)
	--: is(o, Options)
	local history, document = o.browser.history, o.browser.document

	-- The page's address after a window went from the thing at `was` to the one at `now`.
	-- A window that became active meanwhile has said its address itself, in the place of the one before (in_page.program's activated).
	local function note_step(was, now, is_revisit)
		--: is(was, String); is(now, String); is(is_revisit, Boolean)
		if is_revisit then
			if now ~= o.wanted() then history.replaceState(nil, "", o.link_to(now)) end
			return
		end
		if was == now then return end
		if now == o.wanted() then history.replaceState(nil, "", o.link_to(was)) end
		history.pushState(nil, "", o.link_to(now))
	end
	--: is_function(note_step, { String, String, Boolean }, {})
	-- Whether the window's Back or Forward asked for what is opened next.
	local revisits = false
	local function revisiting(run)
		--: is(run, Optional(Function({}, {})))
		return run and function()
			revisits = true
			run()
			revisits = false
		end
	end
	--: is_function(revisiting, { Optional(Function({}, {})) }, { Optional(Function({}, {})) })

	local places = travels.new({ types = o.types,
		-- A page's addresses have no paths on a disk: whatever is shown as a place is one, and the folder that lists a thing is the one above it.
		is_place = function() return true end, parent_of = function(at)
			local place, name = thing.place_of(at)
			if not place or not name or o.is_removed(at) then return nil, "", "" end
			return place, o.name_of(place), name
		end, open = function(at, _, state, into, told, from, wanted)
			local is_revisit, was = revisits, from.thing.at
			revisits = false
			o.open(at, function(new, why)
				if new then
					document.title = new.thing.name
					note_step(was, new.thing.at, is_revisit)
				end
				told(new, why)
			end, { state = state, into = into, from = from, wanted = wanted })
		end, before = o.kept,
		-- What the page kept of a thing stays, also while a window shows it.
		took = function() end, quietly = o.quietly,
		-- Nothing goes to a thing's neighbors in a page.
		steps_of = function() return nil end, is_alone = o.is_alone })
	local travel = { known = places.known, beside = places.beside, show = places.show, into = places.into, to = places.to, up = places.up, back = function(own) return revisiting(places.back(own)) end, forward = function(own) return revisiting(places.forward(own)) end } --: is(travel, thing_windows.Travel)

	return { travel = travel, from = function(at, window)
		if not window or not window.is_place() or window.thing.at == at or o.shows(at) then return false end
		local from = window
		o.reach.find(at, function(found)
			local one = found.is == "done" and thing.read(o.types, found.value.type, found.value.value) or nil
			-- What can't be reached says so where it's opened.
			if found.is ~= "done" or not one or not o.is_open(from) then return o.go(at) end
			local known = { at = at, seen = found.value.at, type = one.type, name = one.name ~= "" and one.name or o.name_of(at), value = one.value, can = one.can } --: is(known, thing.Thing)
			if not places.into(known, from, false, nil) then o.go(at) end
		end)
		return true
	end, back_to = function(at, window)
		local been = window and window.visits
		if not window or not been or o.shows(at) then return false end
		local back, forth = been.next(false), been.next(true)
		local run = back and back.at == at and travel.back(window) or forth and forth.at == at and travel.forward(window) or nil
		if run then run() end
		return run ~= nil
	end, restore = function(own, state)
		local been = type(state) == "table" and state.is == "object" and state.fields.visits or nil
		if been ~= nil then own.visits = visits.new(been) end
	end }
end
--: is_function(M.new, { Options }, { Going })

return M
