-- What a drop does: by itself, or because of the keys held during the drag. Also the text that says so before the drop.
--
--   dropping.new({ keys, can_link, holds }) -> Drops
--     keys: the held modifiers in the order "ctrl+shift+alt" -> "copy", "move" or "link"
--     can_link: whether links can be created
--     holds(address): whether what is dropped into the folder there is put on the shelf (pdog.shelf); nil: there is none
--   drops.carry(things, verb): these are offered from here now. verb: what dropping them into a folder does without keys: "move"; or "copy", if they can only be copied, as from an archive.
--     can_move: whether the keys can make it a move
--     trashes(address): whether what is dropped there is moved to the trash (pdog.trash_actions); nil: nothing is
--   drops.verb(given, folder) -> "copy", "move", "link", "put" (on the shelf) or "trash"; nil if it isn't dropped into a folder, and what is dropped is only opened
--   drops.text(given, folder) -> for example "Move to “Pictures”", or "" if nothing would happen
--   drops.would_put_folder_into_itself(data_offer, folder): Returns whether nothing may be dropped there, because the folder is being dragged itself or is inside a dragged folder, as far as that's known already.
--   drops.check_whether_drop_puts_folder_into_itself(data_offer, folder, on_checked): Calls on_checked(would_put_folder_into_itself) once it's known.
--   drops.on_drag_from_this_program_ended(): The drag of the items of the last set_dragged_items has ended.
-- A folder that was dragged out of a window's path (handed.DRAGGED_OUT_OF_FOLDER_PATH) is only copied, moved or linked while the keys for that are held, and never moved to the trash.
--
-- The keys come from the window under the pointer, or from the start of the drag if the desktop doesn't report them later (window.data_exchange' Given).
local dragged_items = require("pdog.dragged_items")
local handed = require("pdog.item_transfer")
local selections = require("window.data_exchange")
local thing = require("pdog.resource")

local M = {}

--: local Thing = thing.Resource
-- is_copy_only_offer(media_types): what is offered can only be copied, as files of another program (pdog.offers_with_unsaved_changes).
--: Options = { dragged_items = dragged_items.DraggedItems, keys = Map(String, String), can_link = Boolean, holds = Optional(Function({ String }, { Boolean })), trashes = Optional(Function({ String }, { Boolean })), is_copy_only_offer = Optional(Function({ Map(String, Boolean) }, { Boolean })) }
--: is_data_type(Options); extends(Options, dragged_items.DraggedItemsDependency)
--: Drops = { is_drop_of_folder_into_itself = Function({ selections.DataOffer, Optional(Thing) }, { Boolean }), check_is_drop_of_folder_into_itself = Function({ selections.DataOffer, Optional(Thing), Function({ Boolean }, {}) }, {}), on_drag_from_this_program_ended = Function({}, {}), set_dragged_items = Function({ List(Thing), String, Boolean }, {}), verb = Function({ selections.DataOffer, Optional(Thing) }, { Optional(String) }), text = Function({ selections.DataOffer, Optional(Thing) }, { String }) }

local SAID = { copy = "Copy to", move = "Move to", link = "Create link in" }
--: is(SAID, Map(String, String))
-- pdog.shelf's MARK
local FILES, ON_SHELF = "text/uri-list", "application/x-pdog-shelf"

function M.new(o)
	--: is(o, Options)
	--: returns(Drops)
	-- from: the folder that all of them are in, nil if there are several.
	local usual, from, can_move_own = "move", nil, true --: is(usual, String); is(can_move_own, Boolean); is(from, Optional(String))

	local function asked(given)
		--: is(given, selections.DataOffer)
		--: returns(Optional(String))
		local keys = given.get_pressed_modifiers
		local held = keys and keys()
		if not held then return nil end
		local names = {} --: is(names, List(String))
		if held.is_ctrl_pressed then names[#names + 1] = "ctrl" end
		if held.is_shift_pressed then names[#names + 1] = "shift" end
		if held.is_alt_pressed then names[#names + 1] = "alt" end
		return o.keys[table.concat(names, "+")]
	end

	local function verb(given, folder)
		--: is(given, selections.DataOffer); is(folder, Optional(Thing))
		--: returns(Optional(String))
		if not folder then return nil end
		local holds = o.holds
		if holds and holds(folder.address) then return "put" end
		local trashes, is_dragged_out_of_folder_path = o.trashes, given.media_types[handed.DRAGGED_OUT_OF_FOLDER_PATH] == true
		local is_copy_only_offer = o.is_copy_only_offer
		if is_copy_only_offer and is_copy_only_offer(given.media_types) then
			if trashes and trashes(folder.address) then return nil end
			return "copy"
		end
		if trashes and trashes(folder.address) then return not is_dragged_out_of_folder_path and (given.media_types[handed.OWN] or given.media_types[FILES]) and "trash" or nil end
		local is_own, wanted = given.media_types[handed.OWN] == true, asked(given)
		if wanted == "link" and not (o.can_link and (is_own or given.media_types[FILES])) then wanted = nil end
		if is_dragged_out_of_folder_path then return wanted end
		if is_own then return not can_move_own and "copy" or wanted or usual end
		-- Only files are moved, and only if the other program allows it: a text would be lost if saving it failed.
		local can_move = given.is_move_allowed
		if wanted == "move" and not (given.media_types[FILES] and can_move and can_move()) then wanted = nil end
		return wanted or "copy"
	end

	-- The trash and the shelf take a folder from inside it, too.
	local function is_shelf_or_trash(folder)
		--: is(folder, Thing)
		--: returns(Boolean)
		return o.holds ~= nil and o.holds(folder.address) or o.trashes ~= nil and o.trashes(folder.address)
	end

	return { is_drop_of_folder_into_itself = function(data_offer, folder)
		return folder ~= nil and not is_shelf_or_trash(folder) and o.dragged_items.would_put_folder_into_itself(data_offer, folder.address)
	end, check_is_drop_of_folder_into_itself = function(data_offer, folder, on_checked)
		if not folder or is_shelf_or_trash(folder) then return on_checked(false) end
		o.dragged_items.check_whether_drop_puts_folder_into_itself(data_offer, folder.address, on_checked)
	end, on_drag_from_this_program_ended = function() o.dragged_items.set_items_dragged_from_this_program(nil) end, set_dragged_items = function(things, does, can_move)
		o.dragged_items.set_items_dragged_from_this_program(things)
		usual, from, can_move_own = does, nil, can_move
		for i, one in ipairs(things) do
			local place = thing.split_entry_address(one.address)
			if i > 1 and place ~= from then
				from = nil
				break
			end
			from = place
		end
	end, verb = verb, text = function(given, folder)
		local does = verb(given, folder)
		if folder and not does and given.media_types[handed.DRAGGED_OUT_OF_FOLDER_PATH] and not (o.trashes and o.trashes(folder.address)) then return "Hold Ctrl to copy or Shift to move" end
		if not folder or not does then return "" end
		if does == "put" then return given.media_types[ON_SHELF] and "" or "Put on shelf" end
		if does == "trash" then return "Move to trash" end
		if does == "move" and given.media_types[handed.OWN] and from and from == thing.strip_version(folder.address) then return "" end
		return (SAID[does] or "") .. " “" .. folder.name .. "”"
	end }
end

return M
