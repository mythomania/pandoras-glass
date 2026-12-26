-- What is in a file, if one looks at it in a certain way. A ZIP is a file and holds files, and an installer is a program with an archive behind it, so what is in a File
-- is never a fact about it, but what a Format makes of it. Nothing looks inside by itself.
--
--   Format: name: "ZIP". Each is made with what it needs, such as { tools }
--     recognize(file, told): whether the content looks like that. The rest of it can still be broken. It reads little
--     look_inside(file, told): the Inside. Fails if it isn't that, or if it's broken
--   Inside, by `is`:
--     "one content": file: what was packed as a whole, such as with gzip. It knows no name
--     "folder": folder. "files": collection: parts that have no place, but properties that say what they are
--     problems: what is there and can't be shown as it's meant, for people, such as a name that leads out of the archive
--     loses_if_changed: as with file.loses_if_changed, for changes that add or remove something
--
--   What changes something in it replaces the File around it (file.replace, or in pieces), and nothing of that is there if that File can't be replaced. After that the
--   Inside is about the new one. If somebody else changes that File, all fails, and look_inside has to begin again with the File as it is then.
--   One change waits for the other.
--
--   inside.find_formats(formats, file, told): those that recognize it, in the order in which they were given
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
