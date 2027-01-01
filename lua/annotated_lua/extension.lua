-- extension.lua <file.vsix>: makes the extension for VS Code, for `code --install-extension`: vscode/package.json, and the JavaScript of lua/vscode_extension/extension.lua with all that it imports.
local outside = ...
local listed = require("annotated_lua.listed")
-- First, as nothing can be loaded once to_js.lua has the cache.
local inflate, vsix = outside.library("inflate"), outside.library("packages.vsix")
local files, root, made = outside.files, outside.root .. "/", {}
local to = outside.arguments[1]
if not to then
	outside.print_error("extension.lua <file.vsix>")
	return false
end
local ENTRY = "entry=lua/vscode_extension/extension.lua:activate"

local function must(value, why)
	if not value then error(tostring(why), 0) end
	return value
end
local function read(path) return must(files.read_file(root .. path)) end
local list = listed(files, outside.root, function(path) return path:find("%.lua$") ~= nil or path:find("^page/.*%.js$") ~= nil end)
local texts = {}
local own = setmetatable({ arguments = { ENTRY }, input = function() return list end, read = read, output = function(path, text) texts[path] = text end }, { __index = outside })
if not outside.load(outside.directory .. "to_js.lua")(own) then return false end
for path in list:gmatch("[^%z]+") do
	local name = path:match("^page/(.*%.js)$")
	if name then texts[name] = read(path) end
end

-- Only what is imported: page/ has the JavaScript of a whole page.
local waiting, is_written = { "entry.js" }, {}
while #waiting > 0 do
	local path = table.remove(waiting)
	if not is_written[path] then
		is_written[path] = true
		local text = must(texts[path], path .. " is imported, but there is no such file")
		made[path], made[path .. ".map"] = text, texts[path .. ".map"]
		for line in text:gmatch("[^\n]+") do
			local other = line:match('^import .* from "(%..*)";$') or line:match('^} from "(%..*)";$')
			if other then
				local parts = {}
				for part in ((path:match("^.*/") or "") .. other):gmatch("[^/]+") do
					if part == ".." then table.remove(parts) elseif part ~= "." then parts[#parts + 1] = part end
				end
				waiting[#waiting + 1] = table.concat(parts, "/")
			end
		end
	end
end
if to:sub(1, 1) ~= "/" then to = must(files.get_working_directory()) .. "/" .. to end
must(files.replace_file_without_sync(to, vsix(inflate(outside.programs().memory).crc32, read("vscode/package.json"), made)))
outside.print("made " .. to)
return true
