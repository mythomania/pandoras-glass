-- Properties as most stores have them that other programs use, too: names, each with a text or without one. A name without a text is a tag: "red" is the property that
-- property.tag("red") makes, and "tag" with the text "red" is read as the same.
--
--   named_texts.read({ name, text }) -> the property
--   named_texts.write(property) -> { name, text }, or nil and why they can't have it: numbers, times, and an empty text, which can't be told from none
--   named_texts.is_same(one, other): whether both properties say the same
-- For a store that has each name only once:
--   named_texts.change(all, how, property) -> { put, take }: what to write to a store that has `all` now, and what to take away by its name after that. Or nil and why it can't
--     be. how: "set", "add another" or "remove", as a files.file's functions mean it
local property = require("finding.property")

local M = {}

local TAG = property.names.tag

--: NamedText = { name = String, text = String }
--: Change = { put = List(NamedText), take = List(String) }

function M.read(one)
	--: is(one, NamedText)
	if one.text == "" then return property.tag(one.name) end
	return { is = "text", name = one.name, text = one.text }
end
--: is_function(M.read, { NamedText }, { property.Property })

function M.write(this_property)
	--: is(this_property, property.Property)
	if this_property.is ~= "text" then return nil, this_property.name .. " is a " .. this_property.is .. ", and only texts can be kept about files there" end
	if this_property.text == "" then return nil, "an empty text can't be told from none there" end
	if this_property.name == TAG then return { name = this_property.text, text = "" } end
	return { name = this_property.name, text = this_property.text }
end
--: is_function(M.write, { property.Property }, { Optional(NamedText), Optional(String) })

function M.is_same(one, other)
	--: is(one, property.Property)
	--: is(other, property.Property)
	if one.name ~= other.name then return false end
	if one.is == "text" then return other.is == "text" and one.text == other.text
	elseif one.is == "number" then return other.is == "number" and one.number == other.number
	elseif one.is == "time" then return other.is == "time" and one.unix_seconds == other.unix_seconds
	elseif one.is == "yes or no" then return other.is == "yes or no" and one.is_so == other.is_so
	else return one == other end
end
--: is_function(M.is_same, { property.Property, property.Property }, { Boolean })

--: How = OneOf("set", "add another", "remove")
function M.change(all, how, this_property)
	--: is(all, List(NamedText))
	--: is(how, How)
	--: is(this_property, property.Property)
	local new, why = M.write(this_property)
	local put, take = {}, {}
	--: is(put, List(NamedText)); is(take, List(String))
	if how == "remove" then
		for _, one in ipairs(all) do if M.is_same(M.read(one), this_property) then take[#take + 1] = one.name end end
		return { put = put, take = take }, nil
	end
	if not new then return nil, why end
	put[1] = new
	for _, one in ipairs(all) do
		local known = M.read(one)
		if M.is_same(known, this_property) then put = {}
		elseif one.name == new.name and (known.name ~= this_property.name or how ~= "set") then return nil, "files there can have " .. one.name .. " only once"
		elseif how == "set" and known.name == this_property.name and one.name ~= new.name then take[#take + 1] = one.name end
	end
	return { put = put, take = take }, nil
end
--: is_function(M.change, { List(NamedText), How, property.Property }, { Optional(Change), Optional(String) })

return M
