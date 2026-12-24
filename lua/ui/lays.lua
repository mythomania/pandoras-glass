-- The arrangements that a look can name. Each is a module of its own that says what it does in a window and, in CSS, in a
-- page. Another one is a module of the same form and a line here.
--
--   lays.of(lay) -> arrangement (ui.lays.types); always the same one for the same table
--   lays.NONE: the one that holds if a look says none: one below the other, as in any page
local across = require("ui.lays.across")
local down = require("ui.lays.down")
local places = require("ui.lays.places")
local tiles = require("ui.lays.tiles")
local types = require("ui.lays.types")

local M = {}

--: Lay = OneOf(down.Down, across.Across, places.Places, tiles.Tiles)

local made = {}
--: is(made, Map(Lay, types.Arrangement))

local function make(lay)
	--: is(lay, Lay)
	if lay.kind == "down" then return down(lay)
	elseif lay.kind == "across" then return across(lay)
	elseif lay.kind == "places" then return places(lay)
	else return tiles(lay) end
end
--: is_function(make, { Lay }, { types.Arrangement })

M.NONE = down({ kind = "down" })

function M.of(lay)
	--: is(lay, Lay)
	local known = made[lay]
	if not known then
		known = make(lay)
		made[lay] = known
	end
	return known
end
--: is_function(M.of, { Lay }, { types.Arrangement })

return M
