-- Marks as browsers write their bookmarks into a file, for marks.in_file: NETSCAPE-Bookmark-file-1, which all of them read and write. The note has to be an
-- address. It keeps title, tags, a note, and when it was added (a time, "added_at"); in which folder it is ("folder", such as "A/B") is told, but not
-- written. Properties besides these can't be kept.
local in_file = require("marks.in_file")
local property = require("finding.property")
local results = require("results")

local M = {}

local HEAD = '<!DOCTYPE NETSCAPE-Bookmark-file-1>\n<META HTTP-EQUIV="Content-Type" CONTENT="text/html; charset=UTF-8">\n<TITLE>Bookmarks</TITLE>\n<H1>Bookmarks</H1>\n<DL><p>\n'
local ENTITIES = { amp = "&", lt = "<", gt = ">", quot = '"', ["#39"] = "'", apos = "'" }
--: is(ENTITIES, Map(String, String))
local ESCAPES = { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;" }
--: is(ESCAPES, Map(String, String))

local function plain(text)
	--: is(text, String)
	return (text:gsub("&(#?%w+);", function(name)
		--: is(name, String)
		return ENTITIES[name] or "&" .. name .. ";"
	end))
end
--: is_function(plain, { String }, { String })
local function escaped(text)
	--: is(text, String)
	return (text:gsub('[&<>"]', ESCAPES))
end
--: is_function(escaped, { String }, { String })
local function attribute(tag, name)
	--: is(tag, String)
	--: is(name, String)
	for key, value in tag:gmatch('%s([%w_-]+)="([^"]*)"') do if key:upper() == name then return plain(value) end end
	return nil
end
--: is_function(attribute, { String, String }, { Optional(String) })

function M.read(text)
	--: is(text, String)
	local all, losses, folders, heading, at = {}, {}, {}, "", 1
	--: is(all, List(in_file.Entry)); is(losses, List(results.Loss)); is(folders, List(String))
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
				local properties = { property.title(plain(title)) } --: is(properties, List(property.Property))
				for one in (attribute(tag, "TAGS") or ""):gmatch("[^,]+") do properties[#properties + 1] = property.tag(one) end
				local added = tonumber(attribute(tag, "ADD_DATE") or "")
				if added then properties[#properties + 1] = { is = "time", name = "added_at", unix_seconds = added } end
				local note, after_note = text:match("^%s*<[Dd][Dd]>([^<]*)()", after)
				if note and after_note then
					properties[#properties + 1] = property.note((plain(note):gsub("%s+$", "")))
					-- What is before the next one in its line belongs to that.
					after = after_note - #(note:match("\n([ \t]*)$") or "")
				else after = text:match("^[ \t]*\r?\n()", after) or after end
				local path = {}
				--: is(path, List(String))
				for _, one in ipairs(folders) do if one ~= "" then path[#path + 1] = one end end
				if #path > 0 then properties[#properties + 1] = { is = "text", name = "folder", text = table.concat(path, "/") } end
				-- With the <DT> before it, and its place in the line.
				local begin = text:sub(1, from - 1):match("()[ \t]*<[Dd][Tt]>%s*$") or from
				all[#all + 1] = { note = address, properties = properties, from_byte = begin, to_byte = after - 1 }
				at = after
			else losses[#losses + 1] = { what = "a bookmark", content = title and plain(title), why = address and "its title doesn't end" or "it has no address" } end
		end
	end
	return all, losses
end
--: is_function(M.read, { String }, { List(in_file.Entry), List(results.Loss) })

function M.write(note, properties)
	--: is(note, String)
	--: is(properties, List(property.Property))
	if not note:find("^%a[%w+.-]*:%S+$") then return nil, "a file of bookmarks only has what has an address" end
	local title, about, added, tags = nil, nil, nil, {}
	--: is(title, Optional(String)); is(about, Optional(String)); is(added, Optional(Number)); is(tags, List(String))
	for _, one in ipairs(properties) do
		if one.is == "text" and one.name == "tag" and not one.text:find(",") and one.text ~= "" then tags[#tags + 1] = one.text
		elseif one.is == "text" and one.name == "title" and not title and not one.text:find("[\r\n]") then title = one.text
		elseif one.is == "text" and one.name == "note" and not about then about = one.text
		elseif one.is == "time" and one.name == "added_at" and not added then added = one.unix_seconds
		elseif one.name ~= "folder" then return nil, ("a file of bookmarks can't keep this %s"):format(one.name) end
	end
	return "    <DT><A HREF=\"" .. escaped(note) .. '"' .. (added and (' ADD_DATE="%d"'):format(added) or "") .. (#tags > 0 and ' TAGS="' .. escaped(table.concat(tags, ",")) .. '"' or "") .. ">" .. escaped(title or note) .. "</A>\n"
		.. (about and "    <DD>" .. escaped(about) .. "\n" or ""), nil
end
--: is_function(M.write, { String, List(property.Property) }, { Optional(String), Optional(String) })

function M.add(text, new)
	--: is(text, String)
	--: is(new, String)
	if not text:find("%S") then return HEAD .. new .. "</DL><p>\n" end
	local before = text:match("^.*()</[Dd][Ll]>")
	if not before then return text .. new end
	return text:sub(1, before - 1) .. new .. text:sub(before)
end
--: is_function(M.add, { String, String }, { String })

local form = { read = M.read, write = M.write, add = M.add } --: is(form, in_file.Form)
return form
