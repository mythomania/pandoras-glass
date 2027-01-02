-- Finds out during a drag whether a folder would be put into itself or into a folder inside it, where nothing may be dropped.
--
-- The items of a drag from this program are known. Those from another program have to be read from the offer, so until that is done, they
-- count as allowed.
local find_item_containing_folder = require("pdog.find_item_containing_folder")
local resource = require("pdog.resource")
local weak_maps = require("web.weak_map")
local data_exchange = require("window.data_exchange")

local M = {}

--: local DataOffer = data_exchange.DataOffer
--: local Resource = resource.Resource
-- read_item_addresses(text): Returns the addresses of the dragged items that data of this media type lists.
--: ItemListFormat = { item_list_media_type = String, read_item_addresses = Function({ String }, { List(String) }) }
--: is_data_type(ItemListFormat)
-- item_list_formats: The first one that is offered is read.
--: DraggedItemsOptions = { find_item_containing_folder = find_item_containing_folder.FindItemContainingFolder, item_list_formats = List(ItemListFormat) }
--: is_data_type(DraggedItemsOptions); extends(DraggedItemsOptions, find_item_containing_folder.FindItemContainingFolderDependency)
-- items: nil until read.
-- is_refused_by_folder_address: The results so far.
--: DragFromOtherProgram = { dragged_item_list = Optional(List(Resource)), on_items_read = List(Function({}, {})), is_refused_by_folder_address = Map(String, Boolean) }
-- set_items_dragged_from_this_program(items): A drag from this program starts. nil: It has ended.
-- would_put_folder_into_itself(data_offer, folder_address): Returns what is known now.
-- check_whether_drop_puts_folder_into_itself(data_offer, folder_address, on_checked): Calls on_checked(would_put_folder_into_itself), at once if that's already known.
--: DraggedItems = {
--:   set_items_dragged_from_this_program = Function({ Optional(List(Resource)) }, {}),
--:   would_put_folder_into_itself = Function({ DataOffer, String }, { Boolean }),
--:   check_whether_drop_puts_folder_into_itself = Function({ DataOffer, String, Function({ Boolean }, {}) }, {}),
--: }

--: DraggedItemsDependency = { dragged_items = DraggedItems }
--: is_data_type(DraggedItemsDependency)

local MAX_ITEM_LIST_BYTES = 2 ^ 20

function M.create_dragged_items(options)
	--: is(options, DraggedItemsOptions)
	--: returns(DraggedItems)
	local items_dragged_from_this_program, is_drag_from_this_program_refused_by_folder_address = nil, {} --: is(items_dragged_from_this_program, Optional(List(Resource))); is(is_drag_from_this_program_refused_by_folder_address, Map(String, Boolean))
	local drags_from_other_programs = weak_maps.create() --: is(drags_from_other_programs, weak_maps.WeakTable(DataOffer, DragFromOtherProgram))

	local function create_item(address)
		--: is(address, String)
		--: returns(Resource)
		local address_without_version = resource.strip_version(address)
		local _, name = resource.split_entry_address(address_without_version)
		return { address = address_without_version, versioned_address = address, type_name = "", name = name or "", value = {}, can = {} }
	end

	local function get_drag_from_other_program(data_offer)
		--: is(data_offer, DataOffer)
		--: returns(DragFromOtherProgram)
		local known_drag = drags_from_other_programs.get(data_offer)
		if known_drag then return known_drag end
		local offered_format = nil --: is(offered_format, Optional(ItemListFormat))
		for _, item_list_format in ipairs(options.item_list_formats) do
			if not offered_format and data_offer.media_types[item_list_format.item_list_media_type] then offered_format = item_list_format end
		end
		local read_with_limit, item_list_format = data_offer.read_with_limit, offered_format
		local drag = { dragged_item_list = (not read_with_limit or not item_list_format) and {} or nil, on_items_read = {}, is_refused_by_folder_address = {} } --: is(drag, DragFromOtherProgram)
		if read_with_limit and item_list_format then
			read_with_limit(item_list_format.item_list_media_type, MAX_ITEM_LIST_BYTES, function(text)
				local items = {} --: is(items, List(Resource))
				for _, address in ipairs(text and item_list_format.read_item_addresses(text) or {}) do items[#items + 1] = create_item(address) end
				drag.dragged_item_list = items
				for _, on_read in ipairs(drag.on_items_read) do on_read() end
			end)
		end
		drags_from_other_programs.set(data_offer, drag)
		return drag
	end

	local function is_refused(items, is_refused_by_folder_address, folder_address)
		--: is(items, List(Resource)); is(is_refused_by_folder_address, Map(String, Boolean)); is(folder_address, String)
		--: returns(Boolean)
		local is_known_as_refused = is_refused_by_folder_address[folder_address]
		if is_known_as_refused ~= nil then return is_known_as_refused end
		local is_refused_now = options.find_item_containing_folder(items, folder_address) ~= nil
		is_refused_by_folder_address[folder_address] = is_refused_now
		return is_refused_now
	end

	local function would_put_folder_into_itself(data_offer, folder_address)
		--: is(data_offer, DataOffer); is(folder_address, String)
		--: returns(Boolean)
		if items_dragged_from_this_program then return is_refused(items_dragged_from_this_program, is_drag_from_this_program_refused_by_folder_address, folder_address) end
		local drag = get_drag_from_other_program(data_offer)
		return drag.dragged_item_list ~= nil and is_refused(drag.dragged_item_list, drag.is_refused_by_folder_address, folder_address)
	end

	return { set_items_dragged_from_this_program = function(items) items_dragged_from_this_program, is_drag_from_this_program_refused_by_folder_address = items, {} end, would_put_folder_into_itself = would_put_folder_into_itself,
		check_whether_drop_puts_folder_into_itself = function(data_offer, folder_address, on_checked)
			local drag = not items_dragged_from_this_program and get_drag_from_other_program(data_offer) or nil
			if not drag or drag.dragged_item_list then return on_checked(would_put_folder_into_itself(data_offer, folder_address)) end
			drag.on_items_read[#drag.on_items_read + 1] = function() on_checked(is_refused(drag.dragged_item_list or {}, drag.is_refused_by_folder_address, folder_address)) end
		end }
end

return M
