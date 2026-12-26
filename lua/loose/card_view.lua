-- What has nothing of its own to show: a file that nothing here can show, or a tool. A title and a line below it.
--
--   card_view(options) -> view (loose.view); options: title, line; is_tool: it does something to what it's dragged over
local look = require("loose.look")
local views = require("loose.view")

-- About how wide a letter of the line is, and how high a line of it (logical pixels).
local LETTER, LINE = 7.2, 18

--: Options = { around = views.Around, title = String, line = String, is_tool = Boolean }

local function card_view(o)
	--: is(o, Options)
	local sheet = o.is_tool and look.tool or look.file
	return { page = function()
			return { title = o.title, look = sheet, top = {}, main = { kind = "group", key = "all", look = sheet.all, label = o.title, children = {
				{ kind = "text", key = "title", look = sheet.title, text = o.title }, { kind = "text", key = "line", look = sheet.when, text = o.line } } } }
		end, size = function()
			local w = math.min(420, math.max(200, 34 + math.max(9 * #o.title, LETTER * #o.line)))
			return w, 68 + LINE * (math.max(1, math.ceil(LETTER * #o.line / (w - 34))) - 1)
		end, items = function() return {} end, over = views.nothing, close = views.nothing }
end
--: is_function(card_view, { Options }, { views.View })

return card_view
