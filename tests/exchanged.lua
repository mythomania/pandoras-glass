-- For the tests of calendars, tasks and people: the places where cards are kept (lua/cards/card.lua), each with a real server or on the disk.
local M = {}

local function text_of(support, name) return support.read(support.root .. "/data/net/" .. name) end
function M.format(support, kind)
	local module = require("net.content_lines")
	if kind == "contacts" then return module.read(text_of(support, "vcard.abnf")) end
	return module.read(text_of(support, "icalendar.abnf") .. text_of(support, "icalendar.added.abnf"))
end
function M.zones_of(world, support)
	local directory = support.directory_of("ZONEINFO", "Europe/Berlin", "/usr/share/zoneinfo", "/etc/zoneinfo")
	if not directory then support.skip("there is no time zone database (ZONEINFO)") end
	return require("times.zones").of(function(name) return support.read(directory .. "/" .. name) end)
end
function M.dav(world, support, port)
	local dav = require("net.dav")
	return dav.connect(world.tools, world.to(port), dav.service({ dav = text_of(support, "rfc4918.dtd"), calendar = text_of(support, "rfc4791.dtd"), contacts = text_of(support, "rfc6352.dtd"),
		sync = text_of(support, "rfc6578.dtd"), kinds = text_of(support, "rfc5689.dtd"), added = text_of(support, "dav.added.dtd") }, text_of(support, "http-methods.txt")), { base = "", headers = { { "Authorization", "Basic YW5uOng=" } } })
end

-- Each: (world, support, kind, component) -> { cards, put(name, text): as somebody else would, leave() }
M.places = {}
local function served(start)
	return function(world, support, kind, component)
		local own, port = world.directory(), world.port()
		local server, home = start(world, own, port)
		local connection = M.dav(world, support, port)
		local module = require("cards.dav")
		local path = world.value(function(told) return module.add_collection({ connection = connection, path = home, kind = kind, component = component, name = "Mine ä", folder_name = "mine" }, told) end)
		local ending = kind == "calendar" and ".ics" or ".vcf"
		return { connection = connection, cards = module.cards(
{ tools = world.tools, connection = connection, path = path, kind = kind }), collections = function(told) return module.collections({ connection = connection, path = home, kind = kind }, told) end,
			put = function(name, text)
				local ended
				connection.call("put", { href = path .. name .. ending, content = text, ["content-type"] = kind == "calendar" and "text/calendar" or "text/vcard" }, { ended = function(outcome) ended = outcome end })
				world.run(function() return ended end)
				assert(ended.is == "answer", ended.why)
			end, leave = server.stop }
	end
end
M.places.in_radicale = served(function(world, own, port)
	return world.serve(world.need("radicale", "RADICALE"), { "--config", "", "--storage-filesystem-folder", own.path, "--auth-type", "none", "--server-hosts", "127.0.0.1:" .. port }, {}, port), "/ann/"
end)
M.places.in_xandikos = served(function(world, own, port)
	return world.serve(world.need("xandikos", "XANDIKOS"), { "serve", "-d", own.path, "--defaults", "--current-user-principal", "/ann/", "-l", "127.0.0.1", "-p", tostring(port), "--no-detect-systemd" }, { "PYTHONWARNINGS=ignore" }, port), "/ann/calendars/"
end)
function M.places.in_a_folder(world, support, kind)
	local own, ending = world.directory(), kind == "calendar" and ".ics" or ".vcf"
	return { cards = require("cards.in_folder")({ tools = world.tools, folder = world.folder(own.path), ending = ending }), put = function(name, text) own.write(name .. ending, text) end }
end
function M.places.in_a_file(world, support, kind)
	local own = world.directory()
	local name = kind == "calendar" and "all.ics" or "all.vcf"
	return { own = own, file_name = name, cards = require("cards.in_file").of({ folder = world.folder(own.path), name = name, kind = kind }), put = function(_, text)
		local before = support.read(own.path .. "/" .. name) or ""
		if kind == "calendar" and before ~= "" then
			local inner = text:match("^.-(BEGIN:V[ETJ].*)END:VCALENDAR%s*$")
			own.write(name, (before:gsub("END:VCALENDAR%s*$", function() return inner .. "END:VCALENDAR\r\n" end)))
		else own.write(name, before .. text) end
	end }
end

return M
