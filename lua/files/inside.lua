-- The content of files that contain files, such as archives. That depends on how the file is interpreted: an installer can be a program and an archive at once. So a File says nothing
-- about it, and a Format returns it on request. Nothing is ever opened automatically.
--
--   Format: name: such as "ZIP". Each is created with what it needs, such as { tools }
--     recognize(file, told): whether the file looks like this format; it can still be damaged. Reads only a little
--     look_inside(file, told): the Inside. Fails if it isn't this format or is damaged
--   Inside, distinguished by `is`:
--     "one content": file: the unpacked file, without a name, such as from gzip
--     "folder": folder. "files": collection: parts without a hierarchy, described by properties
--     problems: for the user: content that can't be represented, such as a name outside the archive
--     loses_if_changed: as file.loses_if_changed, for adding and removing
--
--   Changing the content replaces the surrounding File, as a whole or in pieces. If that File can't be replaced, the functions for changes are nil. The Inside stays usable after its own
--   changes. If others change the File, everything fails, and look_inside must be called with the current File. Changes run one at a time.
--
--   inside.find_formats(formats, file, told): the formats that recognize the file, in the given order
local collections = require("files.collection")
local files = require("files.file")
local folders = require("folders.folder")
local results = require("results")

local M = {}

--: local Running = results.Running
--: OneContent = { is = "one content", file = files.File }
--: FolderInside = { is = "folder", folder = folders.Folder, problems = List(String), loses_if_changed = List(results.Loss) }
--: FilesInside = { is = "files", collection = collections.Collection, problems = List(String), loses_if_changed = List(results.Loss) }
--: Inside = OneOf(OneContent, FolderInside, FilesInside)
--: Format = { name = String, recognize = results.ReadOnly(Function({ files.File, results.Told(Boolean) }, { Running })), look_inside = results.ReadOnly(Function({ files.File, results.Told(Inside) }, { Running })) }

function M.find_formats(formats, file, told)
	--: is(formats, List(Format))
	--: is(file, files.File)
	--: is(told, results.Told(List(Format)))
	local steps, found, at = results.steps(), {}, 0
	--: is(found, List(Format))
	local function go_on()
		at = at + 1
		local format = formats[at]
		if not format then return told(results.done(found)) end
		steps.now(format.recognize(file, function(result)
			if result.is ~= "done" then return told(result) end
			if result.value then found[#found + 1] = format end
			go_on()
		end))
	end
	--: is_function(go_on, {}, {})
	if #formats > 0 then
		go_on()
		return steps.running
	end
	-- Not before this has returned.
	return file.read_part({ from_byte = 0, count_bytes = 1 }, function() told(results.done(found)) end)
end
--: is_function(M.find_formats, { List(Format), files.File, results.Told(List(Format)) }, { Running })

return M
