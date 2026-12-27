-- Opens PDF files for everything.ways.pdf in a window.
--
--   opening_pdf({ pdf, path_of, network, saving, tools, screen, fonts }) -> an Opener. fonts(): those for text whose font isn't in the document. pdf: linux.system's: pdf.opening. network: linux.network's, or nil: nothing can be downloaded. screen(): the size in logical pixels, and the density
local addresses = require("net.addresses")
local changes = require("things.changes")
local dns = require("net.dns")
local libraries = require("pdf.libraries")
local openings = require("pdf.opening")
local pdfs = require("pdf.pdf")
local pdf_way = require("everything.ways.pdf")
local results = require("results")
local savings = require("files.saving")
local views = require("pdf.view")
local visiting = require("net.visiting")
local web_loading = require("everything.web_loading")

--: extends(views.View, pdf_way.Shown)
--: Options = { pdf = openings.Opening, path_of = Function({ String }, { Optional(String) }), network = Optional(web_loading.Network), saving = savings.Saving, tools = libraries.Tools, screen = Function({}, { views.Screen }), fonts = Function({}, { List(pdfs.Font) }) }

-- A preview is only made of files up to this size (bytes).
local MOST_SMALL = 256 * 2 ^ 20

return function(o)
	--: is(o, Options)
	local reader, library, network = o.pdf.reader, o.pdf.library, o.network
	local noted, running, trouble = changes.new(), nil, nil --: is(running, Optional(results.Running)); is(trouble, Optional(String))
	local function fetch()
		if not library or not network or running then return end
		local web = network
		trouble = nil
		local no = nil --: is(no, Optional(String))
		local visitor = visiting({ tools = web.tools, keeps_cookies = false, headers = {}, reach_of = function(scheme, host, port)
			if scheme ~= "https" then return nil end
			local reach, why = web.secure(host, port, dns.is_public)
			no = why
			return reach
		end, follows = function(address)
			--: is(address, addresses.Address)
			-- Where GitHub has its files. What comes is compared with what it has to be, wherever it's from.
			return address.host == library.host or address.host:find("%.githubusercontent%.com$") ~= nil
		end })
		running = libraries.fetch({ visitor = visitor, saving = o.saving, tools = o.tools, library = library }, function(result)
			running = nil
			trouble = result.is ~= "done" and result.is ~= "stopped" and (no or results.why(result)) or nil
			noted:wrote("")
		end)
		noted:wrote("")
	end
	--: is_function(fetch, {}, {})
	local own = { changes = noted, state = function()
		noted:read("")
		if not library then return "none", nil end
		if library.path() then return "ready", nil end
		return running and "fetching" or network and "missing" or "none", trouble
	end, about = function() return library and { host = library.host, bytes = library.bytes } or nil end, fetch = fetch, stop = function()
		local now = running
		if now then now.stop() end
	end, open = function(around, password, told)
		local path = o.path_of(around.at())
		if not path then return told(nil, "it isn't a file on this computer", false) end
		reader.open(path, password, o.fonts(), function(document, why, needs_password)
			if not document then return told(nil, why, needs_password) end
			local view = views.new({ document = document, kept = around.kept, name = function() return around.thing.name end, screen = o.screen, copy = around.copy, said = around.say, follow = function(address)
				local follow = around.follow_link
				if follow then follow(address) end
			end })
			told({ document = document, shown = view }, nil, false)
		end)
	end, small = function(side, told, of)
		local path, size = o.path_of(of.at), of.part.value.size_bytes
		if not path or type(size) ~= "number" or size > MOST_SMALL or not library or not library.path() then return told(nil) end
		reader.open(path, nil, o.fonts(), function(document)
			if not document then return told(nil) end
			local now, is_drawn = document, false
			-- Called as soon as the size of its first page is known.
			now.changed(function()
				if is_drawn then return end
				is_drawn = true
				local w, h = now.size(1)
				local scale = side / math.max(w, h)
				local wide, high = math.max(1, math.floor(w * scale + 0.5)), math.max(1, math.floor(h * scale + 0.5))
				now.tile(1, wide, high, 0, 0, wide, high, function(image)
					now.close()
					told(image and { picture = image, is_shaped = false } or nil)
				end)
			end)
		end)
	end } --: is(own, pdf_way.Opener)
	return own
end
