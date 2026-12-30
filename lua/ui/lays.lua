-- The layouts that a look can choose. Each is a module that implements it for windows and as CSS for
-- pages. To add one, write a module of the same form and add a line here.
--
--   lays.of(lay) -> arrangement (ui.lays.types); always the same one for the same table
--   lays.NONE: the default if a look doesn't specify one: children below each other
local across = require("ui.lays.across")
local down = require("ui.lays.down")
local places = require("ui.lays.places")
local tiles = require("ui.lays.tiles")
local types = require("ui.lays.types")

local M = {}

--: LayoutStyle = OneOf(down.Down, across.Across, places.Places, tiles.Tiles)

local made = {}
--: is(made, Map(LayoutStyle, types.Arrangement))

local function make(lay)
	--: is(lay, LayoutStyle)
	--: returns(types.Arrangement)
	if lay.discriminator == "down" then return down(lay)
	elseif lay.discriminator == "across" then return across(lay)
	elseif lay.discriminator == "places" then return places(lay)
	else return tiles(lay) end
end

M.NONE = down({ discriminator = "down" })

function M.layout_from_style(lay)
	--: is(lay, LayoutStyle)
	--: returns(types.Arrangement)
	local known = made[lay]
	if not known then
		known = make(lay)
		made[lay] = known
	end
	return known
end

return M
