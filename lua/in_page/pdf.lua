-- Shows PDF files in a web page with the browser's own viewer, which has pages, zoom, search, selection, links and passwords. In windows, everything.ways.pdf does it.
--
--   pdf.new(browser, framed, types) -> a Way. framed(address) -> a Framed: the file at address() in a frame. nil: this browser has no viewer, as on phones
--   Framed: shown: the content of its `document` element. reload(): after the file has changed
local browsers = require("web.browser")
local contents = require("in_page.contents")
local formatted = require("everything.formatted")
local results = require("results")
local shown = require("ui.shown")
local described = require("web.described")
local way = require("everything.way")

local M = {}

--: Framed = { shown = shown.Shown, reload = Function({}, {}) }
--: NewFramed = Function({ Function({}, { String }) }, { Framed })

-- Logical pixels: a page and the viewer's toolbar; and what is there without a viewer, as in everything.ways.pdf.
local WIDE, HIGH, SAYS_W, SAYS_H = 760, 900, 380, 110

function M.new(browser, framed, types)
	--: is(browser, browsers.Window); is(framed, Optional(NewFramed)); is(types, described.Types)
	local function open(around, told)
		--: is(around, way.Around); is(told, Function({ Optional(way.View) }, {}))
		local name = around.thing.name
		if not formatted.is_pdf(name) then return told(nil) end
		if not framed then
			return told({ page = function()
				local sheet = around.seen("text", around.thing).document.sheet
				return { title = name, look = sheet, top = {}, main = { kind = "group", key = "says", look = sheet.says, children = {
					{ kind = "text", key = "no viewer", text = "This browser can't show PDF files." },
					-- In a row, so that it isn't wider than its text.
					{ kind = "group", key = "row", look = sheet.buttons, children = { { kind = "button", key = "download", look = sheet.choice, text = "Download", press = function() contents.download(browser, types, { around.thing }) end } } },
				} } }
			end, size = function() return SAYS_W, SAYS_H end, out = function() return nil end, actions = function() return {} end, looked = way.nothing, close = way.at_once, is_paper = true })
		end
		local own = framed(function() return contents.address(browser, around.part, "application/pdf") end)
		local view = { page = function()
			return { title = name, look = around.seen("text", around.thing).document.sheet, top = {}, main = { kind = "document", key = "pdf", document = "document", label = name } }
		end, documents = function() return own.shown end, size = function(w, h) return math.min(WIDE, w or WIDE), math.min(HIGH, h or HIGH) end, out = function() return nil end, actions = function() return {} end, looked = way.nothing,
			reload = function(tell)
				own.reload()
				tell(nil)
			end, close = way.at_once, is_paper = true } --: is(view, way.View)
		told(view)
	end
	-- Instead of its source, which the Way for texts would show.
	local function small(_, _, _, told, of)
		--: is(told, Function({ Optional(way.Small) }, {})); is(of, way.SmallOf)
		told(formatted.is_pdf(of.name) and { picture = nil, text = nil } or nil)
	end
	--: is_function(small, { String, Function({ results.Told(String) }, {}), Number, Function({ Optional(way.Small) }, {}), way.SmallOf }, {})
	local own = { id = "pdf", shows = "files.file.File", open = open, small = small } --: is(own, way.Way)
	return own
end
--: is_function(M.new, { browsers.Window, Optional(NewFramed), described.Types }, { way.Way })

return M
