-- What two entity tags of folders.folder say about the items that they're of. Those of a disk are made by folders.disk_folder, and for a file they also change with the content.
--
--   entity_tags.is_same_item(one, other): whether both are of the same item, possibly with another content. Also for the texts of other storages, which are only the same if they're equal
--   entity_tags.is_of_file(text) -> whether it's of a file; nil: it isn't of a disk, so that isn't known
--
-- The device number doesn't count here: on btrfs it changes at every start of the computer (docs/kept.md), and steps of undo last longer. So only compare what was at one path.
-- Without a time of birth, a new item can have the inode number of a deleted one. Files then have to have the same content, too; two folders or links can't be told apart.
local M = {}

--: EntityTagParts = { file_type = String, item_identity = String, content_state = String }
local FILE_TYPES = { file = true, dir = true, link = true, other = true } --: is(FILE_TYPES, Set(String))

-- item: the inode number and the time of birth, which can be missing.
local function parts_from_entity_tag(entity_tag)
	--: is(entity_tag, String)
	--: returns(Optional(EntityTagParts))
	local file_type, item_identity = entity_tag:match("^(%a+) %d+ (%d+ .*)$")
	if not file_type or not item_identity or not FILE_TYPES[file_type] then return nil end
	local content_state = "" --: is(content_state, String)
	if file_type == "file" then
		local file_identity, file_content_state = item_identity:match("^(%d+ .*) (%d+ %-?%d+%.%d+)$")
		if not file_identity or not file_content_state then return nil end
		item_identity, content_state = file_identity, file_content_state
	end
	local parts = { file_type = file_type, item_identity = item_identity, content_state = content_state } --: is(parts, EntityTagParts)
	return parts
end

function M.is_same_item(entity_tag, other_entity_tag)
	--: is(entity_tag, String); is(other_entity_tag, String)
	--: returns(Boolean)
	if entity_tag == other_entity_tag then return true end
	local parts, other_parts = parts_from_entity_tag(entity_tag), parts_from_entity_tag(other_entity_tag)
	if not parts or not other_parts or parts.file_type ~= other_parts.file_type or parts.item_identity ~= other_parts.item_identity then return false end
	return not parts.item_identity:match("^%d+ $") or parts.content_state == other_parts.content_state
end

function M.is_file_entity_tag(entity_tag)
	--: is(entity_tag, String)
	--: returns(Optional(Boolean))
	local parts = parts_from_entity_tag(entity_tag)
	if not parts then return nil end
	return parts.file_type == "file"
end

return M
