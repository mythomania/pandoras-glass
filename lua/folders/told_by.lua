-- What two told_by of folders.folder say about the items that they're of. Those of a disk are made by folders.on_disk, and for a file they also change with the content.
--
--   told_by.is_same_item(one, other): whether both are of the same item, possibly with another content. Also for the texts of other storages, which are only the same if they're equal
--   told_by.is_of_file(text) -> whether it's of a file; nil: it isn't of a disk, so that isn't known
--
-- The device number doesn't count here: on btrfs it changes at every start of the computer (docs/kept.md), and steps of undo last longer. So only compare what was at one path.
-- Without a time of birth, a new item can have the inode number of a deleted one. Files then have to have the same content, too; two folders or links can't be told apart.
local M = {}

--: Parts = { kind = String, item = String, content = String }
local KINDS = { file = true, dir = true, link = true, other = true } --: is(KINDS, Set(String))

-- item: the inode number and the time of birth, which can be missing.
local function parts_of(text)
	--: is(text, String)
	local kind, item = text:match("^(%a+) %d+ (%d+ .*)$")
	if not kind or not item or not KINDS[kind] then return nil end
	local content = "" --: is(content, String)
	if kind == "file" then
		local own, rest = item:match("^(%d+ .*) (%d+ %-?%d+%.%d+)$")
		if not own or not rest then return nil end
		item, content = own, rest
	end
	local parts = { kind = kind, item = item, content = content } --: is(parts, Parts)
	return parts
end
--: is_function(parts_of, { String }, { Optional(Parts) })

function M.is_same_item(one, other)
	--: is(one, String); is(other, String)
	if one == other then return true end
	local a, b = parts_of(one), parts_of(other)
	if not a or not b or a.kind ~= b.kind or a.item ~= b.item then return false end
	return not a.item:match("^%d+ $") or a.content == b.content
end
--: is_function(M.is_same_item, { String, String }, { Boolean })

function M.is_of_file(text)
	--: is(text, String)
	local parts = parts_of(text)
	if not parts then return nil end
	return parts.kind == "file"
end
--: is_function(M.is_of_file, { String }, { Optional(Boolean) })

return M
