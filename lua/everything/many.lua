-- A selection of so many things that they aren't all made before something is done with them: a list with a few of them stands for it.
--
--   many.sample(names, listed, folder_at) -> a list of things that stands for these names: one or two of each kind, so that what can be done with it can be offered for all
--   many.of(list) -> Many, or nil: the list is all there is. Whoever acts on a list of things has to ask, or call many.whole first
--     Many: count. at(i): the address without a version. thing(i): made now, about 0.2 ms; as it was when it was selected; or nil
--   many.count(list) -> of the things it stands for
--   many.whole(list, tools, told) -> stop: told(all things), made in slices, so that others get their turn. Also for other lists, then at once
--   many.offer(list, verb, tools, needs_versions, offer) -> Offered of all of them; the content is made once somebody reads it. offer(list): that of a list that is all there is
--     needs_versions: offer() also needs each one's version (thing.seen) for other programs, not only its address
--   many.given(types) -> the list and the verb with which it was offered here, without reading it, or nil: it's from elsewhere, or not the last one
local listed = require("everything.listed")
local reaching = require("everything.reach")
local selections = require("window.selections")
local thing = require("everything.thing")
local way = require("everything.way")

local M = {}

--: local Thing = thing.Thing
--: local Many = way.Many
-- The last ones offered on the clipboard and by dragging. id: a type of their own among the offered ones
--: Last = { id = String, list = List(Thing), verb = String }
--: Tools = { unix_time = Function({}, { Number }), now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}) }

-- Files without an ending count as a kind by their name; there can be very many of them.
local KINDS = 100
-- How long making goes on before others get their turn.
local SLICE_MS = 8

local known = weak_map() --: is(known, Map(List(Thing), Many))
local last, offers = {}, 0 --: is(last, Map(String, Last)); is(offers, Number)

function M.sample(names, all, reach, folder_at)
	--: is(names, List(String)); is(all, listed.Listed); is(reach, reaching.Reach); is(folder_at, String)
	local out, kinds, count = {}, {}, 0 --: is(out, List(Thing)); is(kinds, Map(String, Boolean)); is(count, Number)
	for i, name in ipairs(names) do
		local at = all.index[name]
		if not at or count >= KINDS then continue end
		-- What has no size and isn't a folder can be a link or a device.
		local kind = all.is_folder(at) and "/" or (all.size(at) and "" or "?") .. (name:match("%.([^.]+)$") or name):lower()
		-- Never one alone, as that could be offered more.
		if kinds[kind] and i > 2 then continue end
		local one = all.thing(name)
		if one then
			out[#out + 1] = one
			if not kinds[kind] then kinds[kind], count = true, count + 1 end
		end
	end
	local status = all.status
	known[out] = { folder_at = folder_at, status = function(i) return status and status(all.index[names[i] or ""] or 0) or "" end, is_folder = function(i) return all.is_folder(all.index[names[i] or ""] or 0) end, count = #names, at = function(i) return thing.in_folder(reach, folder_at, names[i] or "") end, name = function(i) return names[i] or "" end, thing = function(i) return all.thing(names[i] or "") end }
	return out
end
--: is_function(M.sample, { List(String), listed.Listed, reaching.Reach, String }, { List(Thing) })

function M.of(list)
	--: is(list, List(Thing))
	return known[list]
end
--: is_function(M.of, { List(Thing) }, { Optional(Many) })

function M.count(list)
	--: is(list, List(Thing))
	local many = known[list]
	return many and many.count or #list
end
--: is_function(M.count, { List(Thing) }, { Number })

-- each(i) for 1 to count.
local function in_slices(count, tools, each, ended)
	--: is(count, Number); is(tools, Tools); is(each, Function({ Number }, {})); is(ended, Function({}, {}))
	local i, is_stopped = 0, false
	local function go()
		if is_stopped then return end
		local till = tools.now_ms() + SLICE_MS
		while i < count do
			i = i + 1
			each(i)
			if tools.now_ms() >= till then break end
		end
		if i >= count then return ended() end
		tools.wake(go, tools.now_ms())
	end
	go()
	return function() is_stopped = true end
end
--: is_function(in_slices, { Number, Tools, Function({ Number }, {}), Function({}, {}) }, { Function({}, {}) })

function M.whole(list, tools, told)
	--: is(list, List(Thing)); is(tools, Tools); is(told, Function({ List(Thing) }, {}))
	local many, out = known[list], {} --: is(out, List(Thing))
	if not many then
		told(list)
		return function() end
	end
	return in_slices(many.count, tools, function(i) out[#out + 1] = many.thing(i) end, function() told(out) end)
end
--: is_function(M.whole, { List(Thing), Tools, Function({ List(Thing) }, {}) }, { Function({}, {}) })

function M.given(types)
	--: is(types, Map(String, Boolean))
	for _, one in pairs(last) do if types[one.id] then return one.list, one.verb end end
	return nil, ""
end
--: is_function(M.given, { Map(String, Boolean) }, { Optional(List(Thing)), String })

function M.offer(list, verb, tools, needs_versions, offer)
	--: is(needs_versions, Boolean)
	--: is(verb, String)
	--: is(list, List(Thing)); is(tools, Tools); is(offer, Function({ List(Thing) }, { selections.Offered }))
	local base, many = offer(list), known[list]
	if not many then return base end
	-- Only the addresses are needed, those with a version for this program itself.
	local plain, versions, waiting = nil, nil, {} --: is(plain, Optional(selections.Offered)); is(versions, Optional(selections.Offered)); is(waiting, List(Function({ selections.Offered }, {})))
	local function light(i, seen)
		--: is(i, Number); is(seen, String)
		local one = { at = many.at(i), seen = seen, type = "", name = many.name(i), value = {}, can = {} } --: is(one, Thing)
		return one
	end
	--: is_function(light, { Number, String }, { Thing })
	local own = base.types[1]
	local types, place = {}, verb == "carry" and "drag" or "clipboard" --: is(types, List(String))
	for i, one in ipairs(base.types) do types[i] = one end
	offers = offers + 1
	local id = ("application/x-everything-many-%.0f-%d"):format(tools.unix_time() * 1000, offers)
	types[#types + 1] = id
	last[place] = { id = id, list = list, verb = verb }
	return { can_move = base.can_move, types = types, keeps = base.keeps, write = function(mime, give)
		if mime ~= own and not needs_versions then
			local now = plain
			if not now then
				local all = {} --: is(all, List(Thing))
				for i = 1, many.count do all[#all + 1] = light(i, "") end
				now = offer(all)
				plain = now
			end
			return now.write(mime, give)
		end
		local there = versions
		if there then return there.write(mime, give) end
		waiting[#waiting + 1] = function(now) now.write(mime, give) end
		if #waiting > 1 then return end
		local all = {} --: is(all, List(Thing))
		in_slices(many.count, tools, function(i)
			local one = many.thing(i)
			if one then all[#all + 1] = light(i, one.seen) end
		end, function()
			local now, asked = offer(all), waiting
			versions, waiting = now, {}
			for _, go_on in ipairs(asked) do go_on(now) end
		end)
	end }
end
--: is_function(M.offer, { List(Thing), String, Tools, Boolean, Function({ List(Thing) }, { selections.Offered }) }, { selections.Offered })

return M
