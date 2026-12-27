-- What a drop does: by itself, or because of the keys held during the drag. Also the text that says so before the drop.
--
--   dropping.new({ keys, can_link, holds }) -> Drops
--     keys: the held modifiers in the order "ctrl+shift+alt" -> "copy", "move" or "link"
--     can_link: whether links can be created
--     holds(address): whether what is dropped into the folder there is put on the shelf (everything.shelf); nil: there is none
--   drops.carry(things, verb): these are offered from here now. verb: what dropping them into a folder does without keys: "move"; or "copy", if they can only be copied, as from an archive.
--     can_move: whether the keys can make it a move
--     trashes(address): whether what is dropped there is moved to the trash (everything.trash_place); nil: nothing is
--   drops.verb(given, folder) -> "copy", "move", "link", "put" (on the shelf) or "trash"; nil if it isn't dropped into a folder, and what is dropped is only opened
--   drops.text(given, folder) -> for example "Move to “Pictures”", or "" if nothing would happen
--
-- The keys come from the window under the pointer, or from the start of the drag if the desktop doesn't report them later (window.selections' Given).
local handed = require("everything.handed")
local selections = require("window.selections")
local thing = require("everything.thing")

local M = {}

--: local Thing = thing.Thing
--: Options = { keys = Map(String, String), can_link = Boolean, holds = Optional(Function({ String }, { Boolean })), trashes = Optional(Function({ String }, { Boolean })) }
--: Drops = { carry = Function({ List(Thing), String, Boolean }, {}), verb = Function({ selections.Given, Optional(Thing) }, { Optional(String) }), text = Function({ selections.Given, Optional(Thing) }, { String }) }

local SAID = { copy = "Copy to", move = "Move to", link = "Create link in" }
--: is(SAID, Map(String, String))
-- everything.shelf's MARK
local FILES, ON_SHELF = "text/uri-list", "application/x-everything-shelf"

function M.new(o)
	--: is(o, Options)
	-- from: the folder that all of them are in, nil if there are several.
	local usual, from, can_move_own = "move", nil, true --: is(usual, String); is(can_move_own, Boolean); is(from, Optional(String))

	local function asked(given)
		--: is(given, selections.Given)
		local keys = given.keys
		local held = keys and keys()
		if not held then return nil end
		local names = {} --: is(names, List(String))
		if held.ctrl then names[#names + 1] = "ctrl" end
		if held.shift then names[#names + 1] = "shift" end
		if held.alt then names[#names + 1] = "alt" end
		return o.keys[table.concat(names, "+")]
	end
	--: is_function(asked, { selections.Given }, { Optional(String) })

	local function verb(given, folder)
		--: is(given, selections.Given); is(folder, Optional(Thing))
		if not folder then return nil end
		local holds = o.holds
		if holds and holds(folder.at) then return "put" end
		local trashes = o.trashes
		if trashes and trashes(folder.at) then return (given.types[handed.OWN] or given.types[FILES]) and "trash" or nil end
		local is_own, wanted = given.types[handed.OWN] == true, asked(given)
		if wanted == "link" and not (o.can_link and (is_own or given.types[FILES])) then wanted = nil end
		if is_own then return not can_move_own and "copy" or wanted or usual end
		-- Only files are moved, and only if the other program allows it: a text would be lost if saving it failed.
		local can_move = given.can_move
		if wanted == "move" and not (given.types[FILES] and can_move and can_move()) then wanted = nil end
		return wanted or "copy"
	end
	--: is_function(verb, { selections.Given, Optional(Thing) }, { Optional(String) })

	return { carry = function(things, does, can_move)
		usual, from, can_move_own = does, nil, can_move
		for i, one in ipairs(things) do
			local place = thing.place_of(one.at)
			if i > 1 and place ~= from then
				from = nil
				break
			end
			from = place
		end
	end, verb = verb, text = function(given, folder)
		local does = verb(given, folder)
		if not folder or not does then return "" end
		if does == "put" then return given.types[ON_SHELF] and "" or "Put on shelf" end
		if does == "trash" then return "Move to trash" end
		if does == "move" and given.types[handed.OWN] and from and from == thing.place(folder.at) then return "" end
		return (SAID[does] or "") .. " “" .. folder.name .. "”"
	end }
end
--: is_function(M.new, { Options }, { Drops })

return M
