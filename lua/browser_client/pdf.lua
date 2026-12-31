-- Shows PDF files in a web page with the browser's own viewer, which has pages, zoom, search, selection, links and passwords. In windows, pdog.viewers.pdf does it.
--
--   pdf.new(browser, framed, types) -> a Way. framed(address) -> a Framed: the file at address() in a frame. nil: this browser has no viewer, as on phones
--   Framed: shown: the content of its `document` element. reload(): after the file has changed
local browsers = require("web.browser")
local contents = require("browser_client.file_urls")
local formatted = require("pdog.formatted_document_types")
local results = require("results")
local shown = require("ui.window_renderer")
local described = require("web.type_descriptions")
local way = require("pdog.viewer")

local M = {}

--: Framed = { shown = shown.DocumentView, reload = Function({}, {}) }
--: NewFramed = Function({ Function({}, { String }) }, { Framed })

-- Logical pixels: a page and the viewer's toolbar; and what is there without a viewer, as in pdog.viewers.pdf.
local WIDE, HIGH, SAYS_W, SAYS_H = 760, 900, 380, 110

function M.new(browser, framed, types)
	--: is(browser, browsers.Window); is(framed, Optional(NewFramed)); is(types, described.TypeDescriptions)
	--: returns(way.Viewer)
	local function open(around, told)
		--: is(around, way.ViewerContext); is(told, Function({ Optional(way.View) }, {}))
		--: returns()
		local name = around.resource.name
		if not formatted.is_pdf(name) then return told(nil) end
		if not framed then
			return told({ page = function()
				local sheet = around.get_theme("text", around.resource).document.sheet
				return { title = name, style_sheet = sheet, header_elements = {}, main_element = { discriminator = "group", key = "says", style_rule = sheet.says, children = {
					{ discriminator = "text", key = "no viewer", text = "This browser can't show PDF files." },
					-- In a row, so that it isn't wider than its text.
					{ discriminator = "group", key = "row", style_rule = sheet.buttons, children = { { discriminator = "button", key = "download", style_rule = sheet.choice, text = "Download", press = function() contents.download(browser, types, { around.resource }) end } } },
				} } }
			end, size = function() return SAYS_W, SAYS_H end, serialize_state = function() return nil end, actions = function() return {} end, check_for_changes = way.do_nothing, close = way.call_immediately, is_paper = true })
		end
		local own = framed(function() return contents.address(browser, around.viewed_part, "application/pdf") end)
		local view = { page = function()
			return { title = name, style_sheet = around.get_theme("text", around.resource).document.sheet, header_elements = {}, main_element = { discriminator = "document", key = "pdf", document_name = "document", accessible_name = name } }
		end, documents = function() return own.shown end, size = function(w, h) return math.min(WIDE, w or WIDE), math.min(HIGH, h or HIGH) end, serialize_state = function() return nil end, actions = function() return {} end, check_for_changes = way.do_nothing,
			reload = function(tell)
				own.reload()
				tell(nil)
			end, close = way.call_immediately, is_paper = true } --: is(view, way.View)
		told(view)
	end
	-- Instead of its source, which the Way for texts would show.
	local function small(_, _, _, told, of)
		--: is(told, Function({ Optional(way.Thumbnail) }, {})); is(of, way.ThumbnailRequest)
		--: is(_, String); is(_, Function({ results.ResultCallback(String) }, {})); is(_, Number)
		--: returns()
		told(formatted.is_pdf(of.name) and { picture = nil, text = nil } or nil)
	end
	local own = { id = "pdf", supported_type_name = "files.file.File", open = open, create_thumbnail = small } --: is(own, way.Viewer)
	return own
end

return M
