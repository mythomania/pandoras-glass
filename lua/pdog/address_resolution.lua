-- What is at an address now, for every place that keeps or lists a thing by its address: the shelf, a board, a saved search, the search window. A thing is kept as its
-- address and the name that it had; this says what the address leads to when it's shown. docs/lists.md, "Things kept by their address"
--
--   things_at.new({ reach, types, title }) -> ThingsAt
--     title(at, told): told(the title that is kept for the thing at an address, or nil), such as a bookmark's; nil: none is kept
--     find(at, told): told(Found), of what is there now
--     is_gone(at) -> whether the last `find` of this address found nothing there. false for one that was never looked for
--   Found: is:
--     "web": a web address (pdog.link_targets' is_web). Nothing is asked: whether it leads somewhere is the browser's to find out. name: its title, or the address
--     "there": thing: what is there. name: what it's called
--     "gone": nothing is there, such as a program that ended or a drive that was taken out. why: as the list says it
--   things_at.link(at, name) -> a Thing that is a link to the address (folders.folder's Link): what stands for a thing where only its address is shown

local links = require("pdog.link_targets")
local reaching = require("pdog.resource_client")
local described = require("web.type_descriptions")
local results = require("results")
local thing = require("pdog.resource")

local M = {}

--: local Thing = thing.Resource
--: Found = {
--:   discriminator = String,
--:   name = String,
--:   thing = Optional(Thing),
--:   why = Optional(String),
--: }
--: Options = {
--:   reach = reaching.ResourceClient,
--:   types = described.TypeDescriptions,
--:   title = Optional(Function({ String, Function({ Optional(String) }, {}) }, {})),
--: }
--: is_data_type(Options)
--: ThingsAt = {
--:   find = Function({ String, Function({ Found }, {}) }, {}),
--:   is_gone = Function({ String }, { Boolean }),
--: }

-- So many addresses are remembered as gone; then all are forgotten, and each is known again after it was looked for.
local MOST_GONE = 2000

function M.link(at, name)
	--: is(at, String); is(name, String)
	--: returns(Thing)
	local own = { address = at, versioned_address = at, type_name = thing.LINK, name = name, value = { discriminator = "link", entity_tag = "", name = name, link_target = at }, can = {} } --: is(own, Thing)
	return own
end

function M.new(o)
	--: is(o, Options)
	--: returns(ThingsAt)
	local gone, count = {}, 0 --: is(gone, Set(String)); is(count, Number)
	local function note(at, is_gone)
		--: is(at, String); is(is_gone, Boolean)
		--: returns()
		if is_gone and not gone[at] then
			if count >= MOST_GONE then gone, count = {}, 0 end
			gone[at], count = true, count + 1
		elseif not is_gone and gone[at] then gone[at], count = nil, count - 1 end
	end
	local own = { find = function(at, told)
		if links.is_web(at) then
			local title = o.title
			if not title then return told({ discriminator = "web", name = at, thing = nil, why = nil }) end
			return title(at, function(kept) told({ discriminator = "web", name = kept and kept ~= "" and kept or at, thing = nil, why = nil }) end)
		end
		local place = thing.strip_version(at)
		o.reach.find_resource(place, function(found)
			local one = found.discriminator == "done" and thing.read(o.types, found.value.type_name, found.value.value) or nil
			if not one then
				note(place, true)
				return told({ discriminator = "gone", name = "", thing = nil, why = found.discriminator ~= "done" and results.error_message_from_result(found) or "no longer there" })
			end
			note(place, false)
			local there = { address = place, versioned_address = found.discriminator == "done" and found.value.address or place, type_name = one.type_name, name = one.name, value = one.value, can = one.can } --: is(there, Thing)
			told({ discriminator = "there", name = one.name, thing = there, why = nil })
		end)
	end, is_gone = function(at) return gone[thing.strip_version(at)] == true end } --: is(own, ThingsAt)
	return own
end

return M
