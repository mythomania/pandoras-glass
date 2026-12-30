-- Compares entity tags of entries (folders.folder). Only understands the format of folders.disk_folder; tags of other storages are opaque.
--
-- The device number in a tag is ignored: on btrfs it changes with every start of the computer (docs/kept.md), and undo steps are kept
-- longer than that. So only compare tags of entries that were found at the same path.
local M = {}

--: EntityTagParts = { file_type = String, item_identity = String, content_state = String }
local FILE_TYPES = { file = true, dir = true, link = true, other = true } --: is(FILE_TYPES, Set(String))

-- item_identity: The inode number and the creation time, which is empty if the file system doesn't provide it.
-- content_state: For files, the size and the modification time; otherwise "".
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

-- is_same_item(entity_tag, other_entity_tag): Returns whether both are tags of the same item, whose content may have changed. Tags of other
--   storages have to be equal. Without a creation time, a new item can have the inode number of a deleted one, so files must also have the
--   same content state; two folders or links with the same inode number can't be distinguished then.
function M.is_same_item(entity_tag, other_entity_tag)
	--: is(entity_tag, String); is(other_entity_tag, String)
	--: returns(Boolean)
	if entity_tag == other_entity_tag then return true end
	local parts, other_parts = parts_from_entity_tag(entity_tag), parts_from_entity_tag(other_entity_tag)
	if not parts or not other_parts or parts.file_type ~= other_parts.file_type or parts.item_identity ~= other_parts.item_identity then return false end
	return not parts.item_identity:match("^%d+ $") or parts.content_state == other_parts.content_state
end

-- is_file_entity_tag(entity_tag): Returns nil if the tag isn't from folders.disk_folder.
function M.is_file_entity_tag(entity_tag)
	--: is(entity_tag, String)
	--: returns(Optional(Boolean))
	local parts = parts_from_entity_tag(entity_tag)
	if not parts then return nil end
	return parts.file_type == "file"
end

return M
