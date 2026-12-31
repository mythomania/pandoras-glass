-- Serves the scripts and style sheets of a page so that browsers can cache them: each URL contains a hash of the content, so a cached file
-- can't belong to another version of the program. These files contain no user data; user data isn't cached.
local hash = require("web.hash")
local web_server = require("web.server")

local M = {}

local MEDIA_TYPES = { js = "text/javascript; charset=utf-8", css = "text/css; charset=utf-8", map = "application/json" }
--: is(MEDIA_TYPES, Map(String, String))

local PageFiles = {}
PageFiles.__index = PageFiles

-- contents_by_file_name: By names such as "songs_page.js" or "list.css". Source maps ("songs_page.js.map") are served without a hash.
function M.new(contents_by_file_name)
	--: is(contents_by_file_name, Map(String, String))
	--: returns(PageFiles)
	local urls_by_file_name, contents_by_path, script_names = {}, {}, {}
	--: is(urls_by_file_name, Map(String, String))
	--: is(contents_by_path, Map(String, web_server.HttpContent))
	--: is(script_names, Map(String, Boolean))
	for file_name, content in pairs(contents_by_file_name) do
		local base_name, extension = file_name:match("^([%w_]+)%.([%w.]+)$")
		local media_type = MEDIA_TYPES[(extension or ""):match("%w*$") or ""]
		if not base_name or not extension or not media_type then error("not the name of a page's file: " .. file_name, 0) end
		if extension == "js" or extension == "css" then
			local url = ("%s.%s.%s"):format(base_name, hash.hex_from_bytes(hash.sha256(content)):sub(1, 32), extension)
			urls_by_file_name[file_name], contents_by_path["/" .. url] = url, { media_type = media_type, body = content, is_cacheable = true }
			if extension == "js" then script_names[base_name] = true end
		else
			contents_by_path["/" .. file_name] = { media_type = media_type, body = content }
		end
	end
	return setmetatable({ urls_by_file_name = urls_by_file_name, contents_by_path = contents_by_path, script_names = script_names }, PageFiles)
end

-- Returns the URL relative to the page, such as "songs_page.0f3a….js".
function PageFiles:get_relative_url(file_name)
	--: is(file_name, String)
	--: returns(String)
	return self.urls_by_file_name[file_name] or error("no such file of a page: " .. file_name, 0)
end

-- Returns the content for a path of a request, or nil if there is none. For a script with an outdated hash, returns a script that reloads
-- the
-- page: the program was replaced after the page had been sent.
function PageFiles:find_content(path)
	--: is(path, String)
	--: returns(Optional(web_server.HttpContent))
	local content = self.contents_by_path[path]
	if content then return content end
	local base_name, content_hash = path:match("^/([%w_]+)%.(%x+)%.js$")
	if not base_name or not content_hash or #content_hash ~= 32 or not self.script_names[base_name] then return nil end
	return { media_type = MEDIA_TYPES.js or "", body = "location.reload();\n" }
end

M.PageFiles = PageFiles

return M
