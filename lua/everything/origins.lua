-- Where a file is from on the web, or where it leads to, if it's a link (.url).
--
--   origins.new({ attributes, read_file }) -> of(path) -> everything.thing_window's Origin, or nil. attributes, read_file: files.on_disk's
--   origins.PROPERTY: the name of the property with the address (https://www.freedesktop.org/wiki/CommonExtendedAttributes/)
--   origins.link_in(text) -> the address in the content of such a file, or nil
local naming = require("loose.naming")
local thing_windows = require("everything.thing_window")

local M = {}

--: Attribute = { name = String, text = String }
--: Options = { attributes = Function({ String }, { Optional(List(Attribute)), Optional(String) }), read_file = Function({ String }, { Optional(String), Optional(String) }) }

M.PROPERTY = "xdg.origin.url"
-- Only these: a link that somebody else made could start a program with others.
local SCHEMES = { http = true, https = true } --: is(SCHEMES, Set(String))

local function usable(address)
	--: is(address, Optional(String))
	local scheme = address and address:match("^(%a[%w+.-]*):")
	return scheme and SCHEMES[scheme:lower()] and address or nil
end
--: is_function(usable, { Optional(String) }, { Optional(String) })

function M.link_in(text)
	--: is(text, String)
	local is_inside = false
	for line in text:gsub("^\239\187\191", ""):gmatch("[^\r\n]+") do
		local section = line:match("^%s*%[(.-)%]%s*$")
		if section then is_inside = section:lower() == "internetshortcut" end
		local key, value = line:match("^%s*(%a+)%s*=%s*(.-)%s*$")
		if is_inside and key and value and key:lower() == "url" then return usable(value) end
	end
	return nil
end
--: is_function(M.link_in, { String }, { Optional(String) })

function M.new(o)
	--: is(o, Options)
	return function(path)
		--: is(path, String)
		if path:lower():find("%.url$") then
			local text = o.read_file(path)
			local address = text and M.link_in(text)
			if address then return { address = address, is_link = true, is_converted = false } end
		end
		for _, one in ipairs(o.attributes(path) or {}) do
			local address = one.name == M.PROPERTY and usable(one.text) or nil
			if address then return { address = address, is_link = false, is_converted = naming.is_converted(path, address) } end
		end
		return nil
	end
end
--: is_function(M.new, { Options }, { Function({ String }, { Optional(thing_windows.Origin) }) })

return M
