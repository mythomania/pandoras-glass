-- What is at an address now, for every place that keeps or lists a thing by its address: the shelf, a board, a saved search, the search window. A thing is kept as its
-- address and the name that it had; this says what the address leads to when it's shown. docs/lists.md, "Things kept by their address"
--
--   things_at.new({ reach, types, title }) -> ThingsAt
--     title(at, told): told(the title that is kept for the thing at an address, or nil), such as a bookmark's; nil: none is kept
--     find(at, told): told(Found), of what is there now
--     is_gone(at) -> whether the last `find` of this address found nothing there. false for one that was never looked for
--   Found: is:
--     "web": a web address (everything.links' is_web). Nothing is asked: whether it leads somewhere is the browser's to find out. name: its title, or the address
--     "there": thing: what is there. name: what it's called
--     "gone": nothing is there, such as a program that ended or a drive that was taken out. why: as the list says it
--   things_at.link(at, name) -> a Thing that is a link to the address (folders.folder's Link): what stands for a thing where only its address is shown

local links = require("everything.links")
local reaching = require("everything.reach")
local described = require("web.described")
local results = require("results")
local thing = require("everything.thing")

local M = {}

--: local Thing = thing.Thing
--: Found = {
--:   is = String,
--:   name = String,
--:   thing = Optional(Thing),
--:   why = Optional(String),
--: }
--: Options = {
--:   reach = reaching.Reach,
--:   types = described.Types,
--:   title = Optional(Function({ String, Function({ Optional(String) }, {}) }, {})),
--: }
--: ThingsAt = {
--:   find = Function({ String, Function({ Found }, {}) }, {}),
--:   is_gone = Function({ String }, { Boolean }),
--: }

-- So many addresses are remembered as gone; then all are forgotten, and each is known again after it was looked for.
local MOST_GONE = 2000

function M.link(at, name)
	--: is(at, String); is(name, String)
	local own = { at = at, seen = at, type = thing.LINK, name = name, value = { is = "link", told_by = "", name = name, leads_to = at }, can = {} } --: is(own, Thing)
	return own
end
--: is_function(M.link, { String, String }, { Thing })

function M.new(o)
	--: is(o, Options)
	local gone, count = {}, 0 --: is(gone, Set(String)); is(count, Number)
	local function note(at, is_gone)
		--: is(at, String); is(is_gone, Boolean)
		if is_gone and not gone[at] then
			if count >= MOST_GONE then gone, count = {}, 0 end
			gone[at], count = true, count + 1
		elseif not is_gone and gone[at] then gone[at], count = nil, count - 1 end
	end
	--: is_function(note, { String, Boolean }, {})
	local own = { find = function(at, told)
		if links.is_web(at) then
			local title = o.title
			if not title then return told({ is = "web", name = at, thing = nil, why = nil }) end
			return title(at, function(kept) told({ is = "web", name = kept and kept ~= "" and kept or at, thing = nil, why = nil }) end)
		end
		local place = thing.place(at)
		o.reach.find(place, function(found)
			local one = found.is == "done" and thing.read(o.types, found.value.type, found.value.value) or nil
			if not one then
				note(place, true)
				return told({ is = "gone", name = "", thing = nil, why = found.is ~= "done" and results.why(found) or "no longer there" })
			end
			note(place, false)
			local there = { at = place, seen = found.is == "done" and found.value.at or place, type = one.type, name = one.name, value = one.value, can = one.can } --: is(there, Thing)
			told({ is = "there", name = one.name, thing = there, why = nil })
		end)
	end, is_gone = function(at) return gone[thing.place(at)] == true end } --: is(own, ThingsAt)
	return own
end
--: is_function(M.new, { Options }, { ThingsAt })

return M
