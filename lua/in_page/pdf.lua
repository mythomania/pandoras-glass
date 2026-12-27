-- Shows PDF files in a web page with the browser's own viewer, which has pages, zoom, search, selection, links and passwords. In windows, everything.ways.pdf does it.
--
--   pdf.new(framed) -> a Way. framed(at, trouble) -> a Framed: the file at the address at() in a frame; trouble(why): it can't be read. nil: this browser has no viewer
--   Framed: shown: the content of its `document` element. reload(told), close()
local formatted = require("everything.formatted")
local results = require("results")
local shown = require("ui.shown")
local way = require("everything.way")

local M = {}

--: Framed = { shown = shown.Shown, reload = Function({ Function({ Optional(String) }, {}) }, {}), close = Function({}, {}) }
--: NewFramed = Function({ Function({}, { String }), Function({ String }, {}) }, { Framed })

-- Logical pixels: a page and the viewer's toolbar.
local WIDE, HIGH = 760, 900

function M.new(framed)
	--: is(framed, Optional(NewFramed))
	local function open(around, told)
		--: is(around, way.Around); is(told, Function({ Optional(way.View) }, {}))
		local name = around.thing.name
		if not framed or not formatted.is_pdf(name) then return told(nil) end
		local own = framed(function() return around.part.at end, around.say)
		local view = { page = function()
			return { title = name, look = around.seen("text", around.thing).document.sheet, top = {}, main = { kind = "document", key = "pdf", document = "document", label = name } }
		end, documents = function() return own.shown end, size = function(w, h) return math.min(WIDE, w or WIDE), math.min(HIGH, h or HIGH) end, out = function() return nil end, actions = function() return {} end, looked = way.nothing,
			reload = own.reload, close = function(tell)
				own.close()
				tell()
			end, is_paper = true } --: is(view, way.View)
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
--: is_function(M.new, { Optional(NewFramed) }, { way.Way })

return M
