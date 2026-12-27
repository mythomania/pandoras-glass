-- Goes from one place to another in the same window, as file managers do, and back; and from a thing to its neighbors in the place it was opened from (everything.stepping).
-- A place is what is shown as one (Own.is_place): a folder, or a file as what is in it, such as an archive.
--
--   travel.new(options) -> thing_window's Travel, for windows that show a place. From any other, and from the shelf, into() says false.
--     beside(own, by), show(own, to): from any window that was handed a stepping, to a neighbor of its thing there; each is a visit that Back returns from
--     open(at, name, state, into, told, from, wanted): opens the thing with this state in that presentation, in which `from` is shown until then; told(its window), or told(nil, why).
--       With wanted.apart, what isn't shown as a place opens as it does by itself, and told() gets that window: one that isn't a place
--     before(key at) -> the state of a thing that was closed, or nil; took(at): it's shown again
--     quietly(own, is_quiet): the view of this window is closed without the person closing a window
--     steps_of: makes the stepping of a place that was left again, from what it wrote. is_alone(own): its window has no other tab
--   The window of a folder that another folder is gone to from stays as large as it is. Anything else gets its own size, as in a window of its own, and Back and Forward bring back
--   the size and the place that the window had there. A window with several tabs stays as it is.
--     is_place(at): what is at this address can be a place though it isn't a folder of a disk or in an archive, as the trash, if its view is one (Own.is_place). nil: nothing is
--     above(at) -> the address and the name of such a place, if it has what is at this address directly in it; nil: the folder above it on the disk does
--   A place that is gone to has the selection and scroll position that it was left with: by Back and Forward the ones of that visit, else those of its last window.
local described = require("web.described")
local addresses = require("folders.remote_address")
local disk = require("everything.disk")
local json = require("web.json")
local reaching = require("everything.reach")
local thing = require("everything.thing")
local thing_window = require("everything.thing_window")
local values = require("web.values")
local visits = require("everything.visits")
local presentations = require("everything.presentation")
local stepping = require("everything.stepping")

local M = {}

local KIND = "folders.folder.Folder"
-- Of a window's state, what is the window's and not the shown thing's.
local OF_WINDOW = { "session", "place", "w", "h", "preview_grew" } --: is(OF_WINDOW, List(String))
local NOT_KEPT = { steps = true, visits = true, through = true, session = true, place = true, w = true, h = true, preview_grew = true } --: is(NOT_KEPT, Set(String))

--: local Json = json.Json
--: local Own = thing_window.Own
--: Options = {
--:   reach = reaching.Reach,
--:   types = described.Types,
--:   open = Function({ String, String, Json, presentations.Presentation, Function({ Optional(Own), String }, {}), Own, Optional(thing_window.Wanted) }, {}),
--:   before = Function({ String }, { Optional(Json) }),
--:   took = Function({ String }, {}),
--:   quietly = Function({ Own, Boolean }, {}),
--:   steps_of = stepping.Make,
--:   is_alone = Function({ Own }, { Boolean }),
--:   is_place = Optional(Function({ String }, { Boolean })),
--:   above = Optional(Function({ String }, { Optional(String), String })),
--: }

local function fields_of(state)
	--: is(state, Optional(Json))
	if type(state) == "table" and state.is == "object" then return state.fields end
	return {}
end
--: is_function(fields_of, { Optional(Json) }, { Map(String, Json) })

local function name_of(path)
	--: is(path, String)
	return path:match("([^/]+)/*$") or path
end
--: is_function(name_of, { String }, { String })

function M.new(o)
	--: is(o, Options)
	local function is_place(own)
		--: is(own, Own)
		local at, is_other = own.thing.at, o.is_place
		return own.is_place() and (disk.path_of(at) ~= nil or disk.inside_of(at) ~= nil or disk.place_of(at) ~= nil or is_other ~= nil and is_other(at))
	end
	--: is_function(is_place, { Own }, { Boolean })

	-- What was asked of a window whose next place isn't there yet, by the window's id: it's done there, one after the other.
	local waiting = {} --: is(waiting, Map(Number, List(Function({ Own }, {}))))
	local function in_turn(own, ask)
		--: is(own, Own); is(ask, Function({ Own }, {}))
		local queue = waiting[own.id]
		if queue then queue[#queue + 1] = ask else ask(own) end
	end
	--: is_function(in_turn, { Own, Function({ Own }, {}) }, {})
	local function arrived(from, now)
		--: is(from, Own); is(now, Own)
		local queue = waiting[from.id] or {}
		waiting[from.id] = nil
		for _, ask in ipairs(queue) do in_turn(now, ask) end
	end

	-- entry: what the place was left as, or nil. steps: what the thing was opened from. keeps_size: the window stays as large as it is. done(): after it's there, with its new window. view: as thing_window's Wanted has it.
	-- apart: nil: whatever it is. "window", "tab": only if it's shown as a place; anything else opens as it does by itself, in a window of its own or as another tab, with `steps`.
	local function go(own, at, name, entry, steps, keeps_size, done, view, apart)
		--: is(own, Own); is(at, String); is(name, String); is(entry, Optional(visits.Entry)); is(steps, Optional(stepping.Stepping)); is(keeps_size, Boolean); is(done, Function({ Own, visits.Entry }, {})); is(view, Optional(String)); is(apart, Optional(String))
		local into = own.again_here()
		if not into then return false end
		local now, state = fields_of(own.out()), {} --: is(state, Map(String, Json))
		for id, one in pairs(fields_of(o.before(at))) do if not NOT_KEPT[id] then state[id] = one end end
		if entry then
			state.view, state.kept = entry.view, entry.kept
		end
		for _, id in ipairs(OF_WINDOW) do state[id] = now[id] end
		if not keeps_size and o.is_alone(own) then
			if not entry then state.w, state.h = nil, nil
			elseif entry.w ~= nil and entry.h ~= nil then state.w, state.h, state.place = entry.w, entry.h, entry.place or now.place end
		end
		state.at = at
		local left = { at = own.thing.at, name = own.thing.name, view = now.view, kept = now.kept, steps = now.steps, w = now.w, h = now.h, place = now.place } --: is(left, visits.Entry)
		local before = own.visits or visits.new(nil)
		o.quietly(own, true)
		waiting[own.id] = waiting[own.id] or {}
		local wanted = nil --: is(wanted, Optional(thing_window.Wanted))
		if apart then wanted = { view = view, apart = { saved = nil, into = apart == "tab" and own.tab_here() or nil, opened = nil } }
		elseif view then wanted = { view = view } end
		o.open(at, name, { is = "object", fields = state }, into, function(new, why)
			if not new then
				o.quietly(own, false)
				own.say(why)
				return arrived(own, own)
			end
			-- It isn't a place and is shown elsewhere: nothing was left here.
			if apart and not new.is_place() then
				o.quietly(own, false)
				if steps then new.hand(steps) end
				return arrived(own, own)
			end
			o.took(new.thing.at)
			new.visits = before
			-- A place has no neighbors to go to.
			new.hand(not apart and steps or nil)
			done(new, left)
			arrived(own, new)
		end, own, wanted)
		return true
	end
	--: is_function(go, { Own, String, String, Optional(visits.Entry), Optional(stepping.Stepping), Boolean, Function({ Own, visits.Entry }, {}), Optional(String), Optional(String) }, { Boolean })
	local function left_by(new, left) if new.visits then new.visits.left(left) end end
	--: is_function(left_by, { Own, visits.Entry }, {})

	-- The folder that contains what is shown, and the name that this has there.
	local function parent_of(at)
		--: is(at, String)
		local path, inside, above = disk.path_of(at), disk.inside_of(at), o.above
		local place, called = nil, "" --: is(place, Optional(String))
		if above then place, called = above(at) end
		if place and path then return place, called, name_of(path) end
		if path then
			if path == "/" then return nil, "", "" end
			local up = path:match("^(.+)/[^/]+$") or "/"
			return disk.at_of(o.reach, up), name_of(up), name_of(path)
		end
		local place = disk.place_of(at)
		if place then
			local names = place.names
			local opened = addresses.read(place.address, true)
			if #names > 1 then return (thing.place_of(at)), names[#names - 1] or "", names[#names] or "" end
			if not opened then return nil, "", "" end
			if #names == 1 then return disk.place_at(o.reach, place.address), addresses.name_of(opened), names[1] or "" end
			-- From the folder that was opened to the one around it on the server. The folder that the login leads to has none that the address tells.
			local up = addresses.above(opened)
			if not up then return nil, "", "" end
			return disk.place_at(o.reach, addresses.write(up)), addresses.name_of(up), addresses.name_of(opened)
		end
		if not inside then return nil, "", "" end
		local names, within = inside.names, inside.within
		if #names > 1 then return (thing.place_of(at)), names[#names - 1] or "", names[#names] or "" end
		-- From the top of an archive to the archive.
		local last = within[#within]
		if not last then return disk.at_of(o.reach, inside.path), name_of(inside.path), names[1] or "" end
		local outer = {} --: is(outer, List(String))
		for i = 1, #within - 1 do outer[i] = within[i] or "" end
		local up = disk.inside_at(o.reach, inside.path, outer)
		for name in last:gmatch("[^/]+") do up = thing.in_folder(o.reach, up, name) end
		return up, name_of(last), names[1] or ""
	end
	--: is_function(parent_of, { String }, { Optional(String), String, String })

	local function revisit(own, is_forth)
		--: is(own, Own); is(is_forth, Boolean)
		local been = own.visits
		local entry = been and been.next(is_forth)
		if not been or not entry then return nil end
		return function()
			in_turn(own, function(now)
				local to = been.next(is_forth)
				local steps = to and to.steps
				if to then go(now, to.at, to.name, to, steps and o.steps_of(steps) or nil, false, function(_, left) been.went(is_forth, left) end) end
			end)
		end
	end
	--: is_function(revisit, { Own, Boolean }, { Optional(Function({}, {})) })

	-- What a window's stepping knows the shown thing as: by the name that it was opened under, if that was a link.
	local function known_of(own)
		--: is(own, Own)
		local through = own.through
		return { at = own.thing.at, name = through and name_of(through) or own.thing.name }
	end
	--: is_function(known_of, { Own }, { stepping.Known })
	-- find(steps, from, told): asks the place for what is to be shown instead. none: said if there is nothing.
	local function step(own, none, find)
		--: is(own, Own); is(none, String); is(find, Function({ stepping.Stepping, stepping.Known, Function({ Optional(stepping.Known) }, {}) }, {}))
		in_turn(own, function(now)
			local steps = now.steps
			if not steps then return end
			-- Until the place has answered, what is asked of the window waits as well.
			waiting[now.id] = {}
			find(steps, known_of(now), function(to)
				if to and go(now, to.at, to.name, nil, steps, false, left_by, nil) then return end
				if not to then now.say(none) end
				arrived(now, now)
			end)
		end)
	end
	--: is_function(step, { Own, String, Function({ stepping.Stepping, stepping.Known, Function({ Optional(stepping.Known) }, {}) }, {}) }, {})

	return { known = known_of, beside = function(own, by)
		if not own.steps or not own.again_here() then return nil end
		return function() step(own, by > 0 and "No next item" or "No previous item", function(steps, from, told) steps.step(from, by, told) end) end
	end, show = function(own, to) step(own, "", function(_, _, told) told(to) end) end, into = function(one, own, is_any, steps, view, as_tab)
		if not is_place(own) then return false end
		-- Pressed again while the first press is still being followed: that was meant once.
		if waiting[own.id] then return true end
		-- Whether a file or a link is shown as a place is only known once it has a view.
		local is_folder = thing.part(o.types, one, KIND) ~= nil
		local is_sure = is_any or is_folder
		return go(own, one.at, one.name, nil, steps, is_folder or not is_any, left_by, view, not is_sure and (as_tab and "tab" or "window") or nil)
	end, to = function(at, name, own)
		if not is_place(own) or own.thing.at == at then return nil end
		return function() if not waiting[own.id] then go(own, at, name, nil, nil, true, left_by, nil, nil) end end
	end, back = function(own) return revisit(own, false) end, forward = function(own) return revisit(own, true) end, up = function(own)
		if not is_place(own) then return nil end
		if not (parent_of(own.thing.at)) then return nil end
		return function()
			in_turn(own, function(now)
				local at, name, from = parent_of(now.thing.at)
				if not at then return end
				go(now, at, name, nil, nil, true, function(new, left)
					left_by(new, left)
					-- As file managers do, so that Return leads back in.
					if from ~= "" then new.select(from) end
				end)
			end)
		end
	end }
end
--: is_function(M.new, { Options }, { thing_window.Travel })

return M
