-- What a folder's view says of the repository that the folder is in (repositories.folder_state): a sign on each thing that isn't as in the last version, the same as a
-- property to show, sort and filter by, and where the folder stands, as a line beside its name. This file has what any view needs of it; who reads the repository is
-- handed in as a Following (pdog.startup.repositories has the one for folders of this computer).
--
--   Following: follow(folder_at, changed) -> a Signs, or nil if nothing can be known of that folder. changed(keys, is_all): these things have another status now;
--     is_all: any of them may. With no keys: where the folder stands is known, or different
--   Signs: status(key), place(): as they're known now; nil: as in the last version, or not known. is_there(): the folder is in a repository
--     look(): the folder may be different now. What was known stays until all of it is read again. stop()
--   repository_signs.PART: the id of the Part of pdog.list_sorting that this is; its property is repository_signs.NAME
--   repository_signs.sign(status) -> a Sign: text: one character. label: the status for people. state: the state that the look colors it by
--   repository_signs.says(place) -> "main · 2 ahead, 1 behind origin/main"; nil: nothing is known
--   repository_signs.supply(supply, signs) -> the same Supply with the status of each thing
local arranging = require("pdog.list_sorting")
local states = require("repositories.folder_state")

local M = {}

local Signs = {} --: is_interface(Signs)
function Signs.status(list_item_key)
	--: is(list_item_key, String)
	--: returns(Optional(states.Status))
end
function Signs.place()
	--: returns(Optional(states.BranchStatus))
end
function Signs.is_there()
	--: returns(Boolean)
end
function Signs.look()
	--: returns()
end
function Signs.stop()
	--: returns()
end
local Following = {} --: is_interface(Following)
function Following.follow(folder_address, on_status_change)
	--: is(folder_address, String); is(on_status_change, Function({ List(String), Boolean }, {}))
	--: returns(Optional(Signs))
end
--: Sign = { text = String, label = String, state = String }

M.PART, M.NAME = "repository", "repository_status"

-- Shapes that differ without their colors. place: where it's sorted, the most urgent first.
local SIGNS = {
	conflicted = { text = "!", label = "Conflicted", state = "conflicted", place = 1 },
	changed = { text = "●", label = "Changed", state = "changed", place = 2 },
	new = { text = "+", label = "New", state = "new", place = 3 },
	ignored = { text = "–", label = "Ignored", state = "ignored", place = 4 },
} --: is(SIGNS, Map(String, { text = String, label = String, state = String, place = Number }))

function M.sign(status)
	--: is(status, states.Status)
	--: returns(Optional(Sign))
	local one = SIGNS[status]
	if not one then return nil end
	local sign = { text = one.text, label = one.label, state = one.state } --: is(sign, Sign)
	return sign
end

function M.describe_branch_status(place)
	--: is(place, Optional(states.BranchStatus))
	--: returns(Optional(String))
	if not place then return nil end
	local branch, version = place.branch, place.version
	local name = branch or version and "No branch, at " .. version
	if not name then return nil end
	local ahead, behind, upstream = place.ahead_count or 0, place.behind_count or 0, place.upstream
	if not upstream or ahead == 0 and behind == 0 then return name end
	local far = {} --: is(far, List(String))
	if ahead > 0 then far[#far + 1] = ("%d ahead"):format(ahead) end
	if behind > 0 then far[#far + 1] = ("%d behind"):format(behind) end
	return name .. " · " .. table.concat(far, ", ") .. " " .. upstream
end

function M.supply(supply, signs)
	--: is(supply, arranging.Supply); is(signs, Signs)
	--: returns(arranging.Supply)
	local own = { keys = supply.keys, mark = function(key)
		local mark, status = supply.mark(key), signs.status(key)
		-- Another mark with another status, so that it's filed again.
		return mark and status and mark .. "!" .. status or mark
	end, name = supply.name, is_folder = supply.is_folder, value = function(key, part)
		if part ~= M.PART then return supply.value(key, part) end
		local status = signs.status(key)
		local sign = status and SIGNS[status]
		return sign and sign.label or nil
	end, sorts = function(key, part)
		if part ~= M.PART then return supply.sorts(key, part) end
		local status = signs.status(key)
		local sign = status and SIGNS[status]
		return sign and sign.place or nil
	end, said = function(key, name)
		if name ~= M.NAME then return supply.said(key, name) end
		return signs.status(key)
	end, properties = function(key)
		local out, status = supply.properties(key), signs.status(key)
		if status then out[#out + 1] = { discriminator = "text", name = M.NAME, text = status } end
		return out
	end, text = function(key, part, count)
		if part ~= M.PART then return supply.text(key, part, count) end
		return nil
	end, want = supply.want, there = supply.there, reading = supply.reading, is_read = supply.is_read, is_least = supply.is_least, offers = function(part)
		return part == M.PART and signs.is_there()
	end } --: is(own, arranging.Supply)
	return own
end

M.Signs, M.Following = Signs, Following
return M
