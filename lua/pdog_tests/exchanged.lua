-- For the tests of calendars, tasks and people: the places where cards are kept (lua/icalendar_vcard/card.lua), on the disk. And time zones.
local M = {}

local function text_of(support, name) return support.read(support.root .. "/data/net/" .. name) end
function M.format(support, kind)
	local module = require("net.content_lines")
	if kind == "contacts" then return module.format_from_grammar(text_of(support, "vcard.abnf")) end
	return module.format_from_grammar(text_of(support, "icalendar.abnf") .. text_of(support, "icalendar.added.abnf"))
end
-- From data/tests/times/zoneinfo: some files of the IANA database, 2026f, as zic made them.
function M.zones_of(support)
	return require("times.time_zones").create_zone_finder(function(name) return support.read(support.root .. "/data/tests/times/zoneinfo/" .. name) end)
end

-- Each: (world, support, kind) -> { cards, put(name, text): as somebody else would }
M.places = {}
function M.places.in_a_folder(world, support, kind)
	local own, ending = world.directory(), kind == "calendar" and ".ics" or ".vcf"
	return { cards = require("icalendar_vcard.in_folder")({ tools = world.tools, folder = world.folder(own.path), ending = ending }), put = function(name, text) own.write(name .. ending, text) end }
end
function M.places.in_a_file(world, support, kind)
	local own = world.directory()
	local name = kind == "calendar" and "all.ics" or "all.vcf"
	return { own = own, file_name = name, cards = require("icalendar_vcard.in_file").of({ now_unix_seconds = world.tools.now_unix_seconds, folder = world.folder(own.path), name = name, kind = kind }), put = function(_, text)
		local before = support.read(own.path .. "/" .. name) or ""
		if kind == "calendar" and before ~= "" then
			local inner = text:match("^.-(BEGIN:V[ETJ].*)END:VCALENDAR%s*$")
			own.write(name, (before:gsub("END:VCALENDAR%s*$", function() return inner .. "END:VCALENDAR\r\n" end)))
		else own.write(name, before .. text) end
	end }
end

return M
