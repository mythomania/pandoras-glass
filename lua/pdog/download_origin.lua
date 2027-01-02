-- Where a file is from on the web, or where it leads to, if it's a link (.url).
--
--   origins.new({ list_extended_attributes, read_file }) -> of(path) -> pdog.resource_window's Origin, or nil. list_extended_attributes, read_file: files.file_system's
--   origins.PROPERTY: the name of the property with the address (https://www.freedesktop.org/wiki/CommonExtendedAttributes/)
--   origins.properties(address, is_converted) -> those for a new file
--   origins.link_in(text) -> the address in the content of such a file, or nil
local files_on_disk = require("files.file_system")
local property = require("search.property")
local thing_windows = require("pdog.resource_window")

local M = {}

-- Set to "yes" where a browser gave a picture that it had converted, instead of the file at that address.
M.CONVERTED = "pdog.converted"
-- What the program wrote until its name changed, which files keep.
local EARLIER_CONVERTED = "everything.converted"

--: Options = { list_extended_attributes = Function({ String }, { Optional(List(files_on_disk.ExtendedAttribute)), Optional(String) }), read_file = Function({ String }, { Optional(String), Optional(String) }) }
--: is_data_type(Options)

M.PROPERTY = "xdg.origin.url"
-- Only these: a link that somebody else made could start a program with others.
local SCHEMES = { http = true, https = true } --: is(SCHEMES, Set(String))

local function usable(address)
	--: is(address, Optional(String))
	--: returns(Optional(String))
	local scheme = address and address:match("^(%a[%w+.-]*):")
	return scheme and SCHEMES[scheme:lower()] and address or nil
end

function M.link_in(text)
	--: is(text, String)
	--: returns(Optional(String))
	local is_inside = false
	for line in text:gsub("^\239\187\191", ""):gmatch("[^\r\n]+") do
		local section = line:match("^%s*%[(.-)%]%s*$")
		if section then is_inside = section:lower() == "internetshortcut" end
		local key, value = line:match("^%s*(%a+)%s*=%s*(.-)%s*$")
		if is_inside and key and value and key:lower() == "url" then return usable(value) end
	end
	return nil
end

function M.properties(address, is_converted)
	--: is(address, String); is(is_converted, Boolean)
	--: returns(List(property.TextProperty))
	local out = { { discriminator = "text", name = M.PROPERTY, text = address } } --: is(out, List(property.TextProperty))
	if is_converted then out[2] = { discriminator = "text", name = M.CONVERTED, text = "yes" } end
	return out
end

function M.new(o)
	--: is(o, Options)
	--: returns(Function({ String }, { Optional(thing_windows.Origin) }))
	return function(path)
		--: is(path, String)
		if path:lower():find("%.url$") then
			local text = o.read_file(path)
			local address = text and M.link_in(text)
			if address then return { address = address, is_link = true, is_converted = false } end
		end
		local address, is_converted = nil, false --: is(address, Optional(String))
		for _, one in ipairs(o.list_extended_attributes(path) or {}) do
			if one.name == M.PROPERTY then address = usable(one.text) end
			if one.name == M.CONVERTED or one.name == EARLIER_CONVERTED then is_converted = true end

		end
		return address and { address = address, is_link = false, is_converted = is_converted } or nil
	end
end

return M
