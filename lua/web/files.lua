-- The program and the style sheets of a page, as a browser may keep them: each has an address with a hash of what is in it, so what
-- is kept can't be of another program. They hold nothing of the person's, whose things aren't kept by a browser.
--
--   files.new(texts) -> files; texts: by name, such as "songs_page.js", "list.css"
--   files:address(name) -> "songs_page.0f3a….js", for a page that lies beside it
--   files:content(path) -> what web.server's content gives for "/songs_page.0f3a….js", and for "/songs_page.js.map" and such; or nil.
--     A script of another program, which was replaced after the page was sent, is one that loads the page again
local hash = require("web.hash")
local servers = require("web.server")

local M = {}

local TYPES = { js = "text/javascript; charset=utf-8", css = "text/css; charset=utf-8", map = "application/json" }
--: is(TYPES, Map(String, String))

local Files = {}
Files.__index = Files

function M.new(texts)
	--: is(texts, Map(String, String))
	--: returns(Files)
	local addresses, contents, scripts = {}, {}, {}
	--: is(addresses, Map(String, String))
	--: is(contents, Map(String, servers.Content))
	--: is(scripts, Map(String, Boolean))
	for name, text in pairs(texts) do
		local before, ending = name:match("^([%w_]+)%.([%w.]+)$")
		local kind = TYPES[(ending or ""):match("%w*$") or ""]
		if not before or not ending or not kind then error("not the name of a page's file: " .. name, 0) end
		if ending == "js" or ending == "css" then
			local address = ("%s.%s.%s"):format(before, hash.hex(hash.sha256(text)):sub(1, 32), ending)
			addresses[name], contents["/" .. address] = address, { media_type = kind, body = text, keep = true }
			if ending == "js" then scripts[before] = true end
		else
			contents["/" .. name] = { media_type = kind, body = text }
		end
	end
	return setmetatable({ addresses = addresses, contents = contents, scripts = scripts }, Files)
end

function Files:address(name)
	--: is(name, String)
	--: returns(String)
	return self.addresses[name] or error("no such file of a page: " .. name, 0)
end

function Files:content(path)
	--: is(path, String)
	--: returns(Optional(servers.Content))
	local there = self.contents[path]
	if there then return there end
	local before, its = path:match("^/([%w_]+)%.(%x+)%.js$")
	if not before or not its or #its ~= 32 or not self.scripts[before] then return nil end
	return { media_type = TYPES.js or "", body = "location.reload();\n" }
end

M.Files = Files

return M
