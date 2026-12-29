-- extension.lua <directory>: makes the extension for VS Code there: vscode/package.json, and lua/in_vscode/extension.lua as JavaScript with all that it imports.
-- Besides what start.lua hands to all, it uses: files (files.on_disk) and root: the repository. The directory is absolute.
local outside = ...
local listed = require("listed")
local files, root, directory = outside.files, outside.root .. "/", outside.arguments[1]
local ENTRY = "entry=lua/in_vscode/extension.lua:activate"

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
		must(files.replace_file(directory .. "/" .. path, text, true))
		if texts[path .. ".map"] then must(files.replace_file(directory .. "/" .. path .. ".map", texts[path .. ".map"], true)) end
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
must(files.replace_file(directory .. "/package.json", read("vscode/package.json"), true))
outside.print("made in " .. directory)
return true
