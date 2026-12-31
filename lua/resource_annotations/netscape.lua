-- Marks as browsers write their bookmarks into a file, for resource_annotations.file_shelf: NETSCAPE-Bookmark-file-1, which all of them read and write. The note has to be an
-- address. It keeps title, tags, a note, and when it was added (a time, "added_at"); in which folder it is ("folder", such as "A/B") is told, but not
-- written. Properties besides these can't be kept.
local in_file = require("resource_annotations.file_shelf")
local property = require("search.property")
local results = require("results")

local M = {}

local HEAD = '<!DOCTYPE NETSCAPE-Bookmark-file-1>\n<META HTTP-EQUIV="Content-Type" CONTENT="text/html; charset=UTF-8">\n<TITLE>Bookmarks</TITLE>\n<H1>Bookmarks</H1>\n<DL><p>\n'
local ENTITIES = { amp = "&", lt = "<", gt = ">", quot = '"', ["#39"] = "'", apos = "'" }
--: is(ENTITIES, Map(String, String))
local ESCAPES = { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;" }
--: is(ESCAPES, Map(String, String))

local function plain(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("&(#?%w+);", function(name)
		--: is(name, String)
		return ENTITIES[name] or "&" .. name .. ";"
	end))
end
local function escaped(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub('[&<>"]', ESCAPES))
end
local function attribute(tag, name)
	--: is(tag, String)
	--: is(name, String)
	--: returns(Optional(String))
	for key, value in tag:gmatch('%s([%w_-]+)="([^"]*)"') do if key:upper() == name then return plain(value) end end
	return nil
end

function M.read(text)
	--: is(text, String)
	--: returns(List(in_file.Entry), List(results.DataLoss))
	local all, losses, folders, heading, at = {}, {}, {}, "", 1
	--: is(all, List(in_file.Entry)); is(losses, List(results.DataLoss)); is(folders, List(String))
	while true do
		local from, stop, tag = text:find("<(%s*[/%a][^>]*)>", at)
		if not from or not stop or not tag then break end
		at = stop + 1
		local name = tag:match("^%s*(/?%w+)")
		local kind = name and name:upper()
		if kind == "H3" then heading = plain(text:match("^([^<]*)", at) or "")
		elseif kind == "DL" then
			folders[#folders + 1] = heading
			heading = ""
		elseif kind == "/DL" then folders[#folders] = nil
		elseif kind == "A" then
			local title, after = text:match("^([^<]*)</[Aa]>()", at)
			local address = attribute(tag, "HREF")
			if title and after and address then
				local properties = { property.create_title_property(plain(title)) } --: is(properties, List(property.Property))
				for one in (attribute(tag, "TAGS") or ""):gmatch("[^,]+") do properties[#properties + 1] = property.create_tag_property(one) end
				local added = tonumber(attribute(tag, "ADD_DATE") or "")
				if added then properties[#properties + 1] = { discriminator = "time", name = "added_at", unix_seconds = added } end
				local note, after_note = text:match("^%s*<[Dd][Dd]>([^<]*)()", after)
				if note and after_note then
					properties[#properties + 1] = property.create_note_property((plain(note):gsub("%s+$", "")))
					-- What is before the next one in its line belongs to that.
					after = after_note - #(note:match("\n([ \t]*)$") or "")
				else after = text:match("^[ \t]*\r?\n()", after) or after end
				local path = {}
				--: is(path, List(String))
				for _, one in ipairs(folders) do if one ~= "" then path[#path + 1] = one end end
				if #path > 0 then properties[#properties + 1] = { discriminator = "text", name = "folder", text = table.concat(path, "/") } end
				-- With the <DT> before it, and its place in the line.
				local begin = text:sub(1, from - 1):match("()[ \t]*<[Dd][Tt]>%s*$") or from
				all[#all + 1] = { reference = address, properties = properties, from_byte = begin, to_byte = after - 1 }
				at = after
			else losses[#losses + 1] = { lost_item_description = "a bookmark", identifying_content = title and plain(title), reason = address and "its title doesn't end" or "it has no address" } end
		end
	end
	return all, losses
end

function M.write(note, properties)
	--: is(note, String)
	--: is(properties, List(property.Property))
	--: returns(Optional(String), Optional(String))
	if not note:find("^%a[%w+.-]*:%S+$") then return nil, "a bookmark file can only contain web addresses" end
	local title, about, added, tags = nil, nil, nil, {}
	--: is(title, Optional(String)); is(about, Optional(String)); is(added, Optional(Number)); is(tags, List(String))
	for _, one in ipairs(properties) do
		if one.discriminator == "text" and one.name == "tag" and not one.text:find(",") and one.text ~= "" then tags[#tags + 1] = one.text
		elseif one.discriminator == "text" and one.name == "title" and not title and not one.text:find("[\r\n]") then title = one.text
		elseif one.discriminator == "text" and one.name == "note" and not about then about = one.text
		elseif one.discriminator == "time" and one.name == "added_at" and not added then added = one.unix_seconds
		elseif one.name ~= "folder" then return nil, ("a file of bookmarks can't keep this %s"):format(one.name) end
	end
	return "    <DT><A HREF=\"" .. escaped(note) .. '"' .. (added and (' ADD_DATE="%d"'):format(added) or "") .. (#tags > 0 and ' TAGS="' .. escaped(table.concat(tags, ",")) .. '"' or "") .. ">" .. escaped(title or note) .. "</A>\n"
		.. (about and "    <DD>" .. escaped(about) .. "\n" or ""), nil
end

function M.add(text, new)
	--: is(text, String)
	--: is(new, String)
	--: returns(String)
	if not text:find("%S") then return HEAD .. new .. "</DL><p>\n" end
	local before = text:match("^.*()</[Dd][Ll]>")
	if not before then return text .. new end
	return text:sub(1, before - 1) .. new .. text:sub(before)
end

local form = { read = M.read, write = M.write, add = M.add } --: is(form, in_file.Form)
return form
