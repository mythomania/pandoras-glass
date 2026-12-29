-- Where the JavaScript of a file goes, and how files name each other.
local paths = {}

-- A path like those of the Lua files, for page/lua.js.
paths.HELPERS = "lua/lua.lua"

-- lua/ui/list.lua -> ui/list.js
function paths.output(path)
	return (path:gsub("^lua/", ""):gsub("%.lua$", ".js"))
end
--: is_function(paths.output, { String }, { String })

-- lua/ui/list.lua -> ui__list, for one that its user gives no name
function paths.name(path)
	return (path:gsub("^lua/", ""):gsub("%.lua$", ""):gsub("/", "__"):gsub("[^%w_]", "_"))
end
--: is_function(paths.name, { String }, { String })

-- How the output of one file names that of another.
function paths.relative(from, to)
	local here, there = {}, {}
	for name in paths.output(from):gmatch("[^/]+") do
		here[#here + 1] = name
	end
	for name in paths.output(to):gmatch("[^/]+") do
		there[#there + 1] = name
	end
	local same = 1
	while same < #here and same < #there and here[same] == there[same] do
		same = same + 1
	end
	return (same == #here and "./" or ("../"):rep(#here - same)) .. table.concat(there, "/", same)
end
--: is_function(paths.relative, { String, String }, { String })

return paths
