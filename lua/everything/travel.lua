-- Goes from one folder to another in the same window, as file managers do, and back.
--
--   travel.new(options) -> thing_window's Travel, for windows that show a folder or what is in an archive. From any other, such as the shelf, into() says false
--     open(at, name, state, into, told, from): opens the thing with this state in that presentation, in which `from` is shown until then; told(its window), or told(nil, why)
--     before(key at) -> the state of a thing that was closed, or nil; took(at): it's shown again
--     quietly(own, is_quiet): the view of this window is closed without the person closing a window
--     is_place(at): a place that isn't a folder of a disk or in an archive, and has such folders in it, as the trash: it's gone into and out of like one. nil: there is none
--     above(at) -> the address and the name of such a place, if it has what is at this address directly in it; nil: the folder above it on the disk does
--   A place that is gone to has the selection and scroll position that it was left with: by Back and Forward the ones of that visit, else those of its last window.
local described = require("web.described")
local disk = require("everything.disk")
local json = require("web.json")
local reaching = require("everything.reach")
local thing = require("everything.thing")
local thing_window = require("everything.thing_window")
local values = require("web.values")
local visits = require("everything.visits")
local presentations = require("everything.presentation")

local M = {}

local KIND, ARCHIVE = "folders.folder.Folder", "archive"
-- Of a window's state, what is the window's and not the shown thing's.
local OF_WINDOW = { "session", "place", "w", "h" } --: is(OF_WINDOW, List(String))
local NOT_KEPT = { visits = true, through = true, session = true, place = true, w = true, h = true } --: is(NOT_KEPT, Set(String))

--: local Json = json.Json
--: local Own = thing_window.Own
--: Options = {
--:   reach = reaching.Reach,
--:   types = described.Types,
--:   open = Function({ String, String, Json, presentations.Presentation, Function({ Optional(Own), String }, {}), Own }, {}),
--:   before = Function({ String }, { Optional(Json) }),
--:   took = Function({ String }, {}),
--:   quietly = Function({ Own, Boolean }, {}),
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
		if is_other and is_other(at) then return true end
		return (own.folder() ~= nil or own.way() == ARCHIVE) and (disk.path_of(at) ~= nil or disk.inside_of(at) ~= nil)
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

	-- entry: what the place was left as, or nil. done(): after it's there, with its new window.
	local function go(own, at, name, entry, done)
		--: is(own, Own); is(at, String); is(name, String); is(entry, Optional(visits.Entry)); is(done, Function({ Own, visits.Entry }, {}))
		local into = own.again_here()
		if not into then return false end
		local now, state = fields_of(own.out()), {} --: is(state, Map(String, Json))
		for id, one in pairs(fields_of(o.before(at))) do if not NOT_KEPT[id] then state[id] = one end end
		if entry then
			state.view, state.kept = entry.view, entry.kept
		end
		for _, id in ipairs(OF_WINDOW) do state[id] = now[id] end
		state.at = at
		local left = { at = own.thing.at, name = own.thing.name, view = now.view, kept = now.kept } --: is(left, visits.Entry)
		local before = own.visits or visits.new(nil)
		o.quietly(own, true)
		waiting[own.id] = {}
		o.open(at, name, { is = "object", fields = state }, into, function(new, why)
			if not new then
				o.quietly(own, false)
				own.say(why)
				return arrived(own, own)
			end
			o.took(new.thing.at)
			new.visits = before
			done(new, left)
			arrived(own, new)
		end, own)
		return true
	end
	--: is_function(go, { Own, String, String, Optional(visits.Entry), Function({ Own, visits.Entry }, {}) }, { Boolean })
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

	local function step(own, is_forth)
		--: is(own, Own); is(is_forth, Boolean)
		local been = own.visits
		local entry = been and been.next(is_forth)
		if not been or not entry then return nil end
		return function()
			in_turn(own, function(now)
				local to = been.next(is_forth)
				if to then go(now, to.at, to.name, to, function(_, left) been.went(is_forth, left) end) end
			end)
		end
	end
	--: is_function(step, { Own, Boolean }, { Optional(Function({}, {})) })

	return { into = function(one, own, is_any)
		if not is_place(own) or not is_any and not thing.part(o.types, one, KIND) then return false end
		-- Pressed again while the first press is still being followed: that was meant once.
		if waiting[own.id] then return true end
		return go(own, one.at, one.name, nil, left_by)
	end, to = function(at, name, own)
		if not is_place(own) or own.thing.at == at then return nil end
		return function() if not waiting[own.id] then go(own, at, name, nil, left_by) end end
	end, back = function(own) return step(own, false) end, forward = function(own) return step(own, true) end, up = function(own)
		if not is_place(own) then return nil end
		if not (parent_of(own.thing.at)) then return nil end
		return function()
			in_turn(own, function(now)
				local at, name, from = parent_of(now.thing.at)
				if not at then return end
				go(now, at, name, nil, function(new, left)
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
