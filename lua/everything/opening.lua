-- An Opener for this computer.
--
--   opening({ at, kind, home, tools }) -> an Opener. at(path) -> a folder.Folder; kind(path) -> "file", "dir" or nil, as linux.files has it; home: the path of one's own folder
local folders = require("folders.folder")
local opener = require("everything.opener")
local results = require("results")

--: Options = { at = Function({ String }, { folders.Folder }), kind = Function({ String }, { Optional(String) }), home = String, tools = results.Tools }

local function opening(o)
	--: is(o, Options)
	return { open_folder = function(where, told)
		local path = where.path:match("^%s*(.-)%s*$") or ""
		if path == "~" or path:sub(1, 2) == "~/" then path = o.home .. path:sub(2) end
		if #path > 1 then path = path:gsub("/+$", "") end
		if path:sub(1, 1) ~= "/" then return results.later(o.tools, told, results.failed("A path begins with “/” or “~/”.")) end
		local kind = o.kind(path)
		if not kind then return results.later(o.tools, told, results.failed("There is nothing at " .. path .. ".")) end
		if kind ~= "dir" then return results.later(o.tools, told, results.failed(path .. " isn't a folder.")) end
		return results.later(o.tools, told, results.done(o.at(path)))
	end }
end
--: is_function(opening, { Options }, { opener.Opener })

return opening
