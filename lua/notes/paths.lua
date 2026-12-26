-- Keys that are paths, for notes in files: "a/b/Note.md", without anything before the first part.
--
--   paths.folder(path) -> "a/b", "" for the outermost. paths.name(path) -> "Note.md". paths.join(folder, name)
--   paths.split(name) -> "Note", ".md". A dot at the beginning begins no ending
--   paths.resolve(folder, written) -> the path that "../c/x.md" is from there, or nil if it leads out
--   paths.relative(folder, path) -> how it's written from there
--   paths.problem(name, more) -> why a file can't be called that everywhere, or nil. more: other signs that it may not have

local M = {}


function M.folder(path)
	--: is(path, String)
	return path:match("^(.*)/[^/]*$") or ""
end
--: is_function(M.folder, { String }, { String })
function M.name(path)
	--: is(path, String)
	return path:match("[^/]*$") or ""
end
--: is_function(M.name, { String }, { String })
function M.join(folder, name) return folder == "" and name or folder .. "/" .. name end
--: is_function(M.join, { String, String }, { String })
function M.split(name)
	--: is(name, String)
	local stem, ending = name:match("^(.+)(%.[^./]*)$")
	return stem or name, ending or ""
end
--: is_function(M.split, { String }, { String, String })

function M.resolve(folder, written)
	--: is(folder, String); is(written, String)
	local parts = {}
	--: is(parts, List(String))
	local whole = written:sub(1, 1) == "/" and written or folder .. "/" .. written
	for part in whole:gmatch("[^/]+") do
		if part == ".." then if not table.remove(parts) then return nil end
		elseif part ~= "." then parts[#parts + 1] = part end
	end
	return table.concat(parts, "/")
end
--: is_function(M.resolve, { String, String }, { Optional(String) })

function M.relative(folder, path)
	--: is(folder, String); is(path, String)
	local from, to = {}, {}
	--: is(from, List(String)); is(to, List(String))
	for part in folder:gmatch("[^/]+") do from[#from + 1] = part end
	for part in path:gmatch("[^/]+") do to[#to + 1] = part end
	local same = 0
	while same < #from and same < #to - 1 and from[same + 1] == to[same + 1] do same = same + 1 end
	return ("../"):rep(#from - same) .. table.concat(to, "/", same + 1)
end
--: is_function(M.relative, { String, String }, { String })

function M.problem(name, more)
	--: is(name, String); is(more, String)
	if not name:find("%S") then return "it needs a name" end
	if name:find("^%.") then return "a name that begins with a dot is hidden" end
	if name:find("[%z\1-\31/\\:*?\"<>|]") then return ("%q has a sign that names of files can't have everywhere"):format(name) end
	if name:find("^%s") or name:find("[%s.]$") then return "a name can't begin or end with a space, or end with a dot" end
	if #name > 200 then return "this is too long for a name of a file" end
	for i = 1, #more do if name:find(more:sub(i, i), 1, true) then return ("%q can't be in the title of a note there"):format(more:sub(i, i)) end end
	return nil
end
--: is_function(M.problem, { String, String }, { Optional(String) })

return M
