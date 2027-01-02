-- create_find_item_containing_folder(item_locations, find_large_selection): Returns find_item_containing_folder(items, folder_address), which returns the name of the
--   first item that is this folder or contains it, or nil. Such an item can't be put into the folder.
local resource = require("pdog.resource")
local texts = require("unicode.text_operations")
local viewer = require("pdog.viewer")

-- Both return a path whose parts are separated by "/", so that the location of everything in a folder begins with the folder's and "/".
-- get_item_location(address): Where the item itself is. If it's a link, that's the place of the link.
-- get_folder_location(address): Where the folder is that the address leads to, through any links.
--: ItemLocations = { get_item_location = Function({ String }, { String }), get_folder_location = Function({ String }, { String }) }
--: is_data_type(ItemLocations)
--: FindItemContainingFolder = Function({ List(resource.Resource), String }, { Optional(String) })
--: FindItemContainingFolderDependency = { find_item_containing_folder = FindItemContainingFolder }
--: is_data_type(FindItemContainingFolderDependency)

-- find_large_selection(items): Returns all items of a list that stands for more than it contains (pdog.large_selection), or nil.
return function(item_locations, find_large_selection)
	--: is(item_locations, ItemLocations); is(find_large_selection, Function({ List(resource.Resource) }, { Optional(viewer.Many) }))
	--: returns(FindItemContainingFolder)
	return function(items, folder_address)
		local folder_location = item_locations.get_folder_location(folder_address) .. "/"
		local function contains_folder(item_address)
			--: is(item_address, String)
			--: returns(Boolean)
			return texts.starts_with(folder_location, item_locations.get_item_location(item_address) .. "/")
		end
		local selection = find_large_selection(items)
		if not selection then
			for _, item in ipairs(items) do if contains_folder(item.address) then return item.name end end
			return nil
		end
		-- There can be very many files, and getting a location costs.
		for i = 1, selection.count do if selection.is_folder(i) and contains_folder(selection.at(i)) then return selection.name(i) end end
		return nil
	end
end
