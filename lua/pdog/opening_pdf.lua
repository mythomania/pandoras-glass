-- Opens PDF files for pdog.viewers.pdf in a window.
--
--   opening_pdf({ pdf, path_of, network, saving, tools, screen, fonts }) -> an Opener. fonts(): those for text whose font isn't in the document. pdf: linux.system's: pdf.open_pdf. network: linux.network's, or nil: nothing can be downloaded. screen(): the size in logical pixels, and the density
local addresses = require("net.urls")
local changes = require("object_store.change_tracking")
local dns = require("net.dns")
local libraries = require("pdf.libraries")
local networks = require("net.network")
local openings = require("pdf.open_pdf")
local pdfs = require("pdf.pdf")
local pdf_way = require("pdog.viewers.pdf")
local results = require("results")
local savings = require("files.save_queue")
local views = require("pdf.view")
local visiting = require("net.url_fetcher")

--: extends(views.View, pdf_way.Shown)
--: Options = { pdf = openings.Opening, path_of = Function({ String }, { Optional(String) }), network = Optional(networks.Network), saving = savings.SaveQueue, tools = libraries.PdfiumDownloadDependencies, screen = Function({}, { views.Screen }), fonts = Function({}, { List(pdfs.Font) }) }
--: is_data_type(Options)

-- A preview is only made of files up to this size (bytes).
local MOST_SMALL = 256 * 2 ^ 20

return function(o)
	--: is(o, Options)
	local reader, library, network = o.pdf.reader, o.pdf.library, o.network
	local noted, running, trouble = changes.create_change_log(), nil, nil --: is(running, Optional(results.Operation)); is(trouble, Optional(String))
	local function fetch()
		--: returns()
		if not library or not network or running then return end
		local web = network
		trouble = nil
		local no = nil --: is(no, Optional(String))
		local visitor = visiting.create_url_fetcher({ dependencies = web.dependencies, has_cookies = false, headers = {}, get_allowed_connector = function(scheme, host, port)
			if scheme ~= "https" then return nil end
			local reach, why = web.create_tls_connector(host, port, dns.is_public_address)
			no = why
			return reach
		end, should_follow_redirect = function(address)
			--: is(address, addresses.Url)
			-- Where GitHub has its files. What comes is compared with what it has to be, wherever it's from.
			return address.host == library.host or address.host:find("%.githubusercontent%.com$") ~= nil
		end })
		running = libraries.fetch({ visitor = visitor, saving = o.saving, dependencies = o.tools, library = library }, function(result)
			running = nil
			trouble = result.discriminator ~= "done" and result.discriminator ~= "stopped" and (no or results.error_message_from_result(result)) or nil
			noted:record_change("")
		end)
		noted:record_change("")
	end
	local own = { changes = noted, state = function()
		noted:record_read("")
		if not library then return "none", nil end
		if library.path() then return "ready", nil end
		return running and "fetching" or network and "missing" or "none", trouble
	end, about = function() return library and { host = library.host, bytes = library.bytes } or nil end, fetch = fetch, stop = function()
		local now = running
		if now then now.cancel() end
	end, open = function(around, password, told)
		local path = o.path_of(around.get_address())
		if not path then return told(nil, "it isn't a file on this computer", false) end
		reader.open(path, password, o.fonts(), function(document, why, needs_password)
			if not document then return told(nil, why, needs_password) end
			local view = views.new({ document = document, ui_state = around.kept, name = function() return around.resource.name end, screen = o.screen, copy = around.copy, show_message = around.show_message, follow = function(address)
				local follow = around.follow_link
				if follow then follow(address) end
			end })
			told({ document = document, shown = view }, nil, false)
		end)
	end, small = function(side, told, of)
		local path, size = o.path_of(of.at), of.viewed_part.value.size_bytes
		if not path or type(size) ~= "number" or size > MOST_SMALL or not library or not library.path() then return told(nil) end
		reader.open(path, nil, o.fonts(), function(document)
			if not document then return told(nil) end
			local now, is_drawn = document, false
			-- Called as soon as the size of its first page is known.
			now.set_change_callback(function()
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
