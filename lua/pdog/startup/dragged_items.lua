-- Creates the pdog.dragged_items of the desktop program.
-- get_address_outside_of_shelf(address): For an item on the shelf, returns the address of the item itself, and otherwise the same address.
--: local disk = require("pdog.disk")
local dragged_items = require("pdog.dragged_items")
local find_item_containing_folder = require("pdog.find_item_containing_folder")
local item_transfer = require("pdog.item_transfer")
local received_data = require("data_transfer.received_data")
local resource_client = require("pdog.resource_client")

return function(disk_addresses, client, find_containing_item, get_address_outside_of_shelf)
	--: is(disk_addresses, disk.DiskAddresses); is(client, resource_client.ResourceClient); is(find_containing_item, find_item_containing_folder.FindItemContainingFolder)
	--: is(get_address_outside_of_shelf, Function({ String }, { String }))
	--: returns(dragged_items.DraggedItems)
	return dragged_items.create_dragged_items({
		find_item_containing_folder = function(items, folder_address) return find_containing_item(items, get_address_outside_of_shelf(folder_address)) end,
		item_list_formats = {
			{ item_list_media_type = item_transfer.OWN, read_item_addresses = function(text)
				local _, addresses = item_transfer.read(text)
				return addresses
			end },
			{ item_list_media_type = "text/uri-list", read_item_addresses = function(text)
				local addresses = {} --: is(addresses, List(String))
				for _, path in ipairs((received_data.addresses(text))) do addresses[#addresses + 1] = disk_addresses.entry_address_from_path(client, path) end
				return addresses
			end },
		},
	})
end
