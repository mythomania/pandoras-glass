-- Stands in for a program that reads what is said on a page: it says that the same four lines are on each, at the same places. What it is
-- handed, and how it writes, is as a real one would have it.
--
--   scan_reader(store, page, width, height, ended): store: from keeper.for_program(scan_reader.AUTHOR, page); width, height: of its
--     picture; ended(why): once it's written, or with why it isn't
local places = require("things.places")
local reading = require("things.reading")
local stores = require("things.store")

local M = {}

M.AUTHOR = { program = "example reader", version = "1" }
--: is(M.AUTHOR, stores.Author)

-- As they are read, from the upper right; in hundredths of the picture. 日寺間 is what a program makes of 時間, for a person to correct.
local LINES = { { text = "日寺間がない!", x = 80, y = 6, w = 10, h = 22 }, { text = "どこへ行くの?", x = 12, y = 9, w = 9, h = 20 }, { text = "すぐに戻る。", x = 66, y = 54, w = 9, h = 18 },
	{ text = "待って!", x = 22, y = 72, w = 10, h = 14 } }
--: is(LINES, List({ text = String, x = Number, y = Number, w = Number, h = Number }))

function M.read(store, id, width, height, ended)
	--: is(store, stores.Store)
	--: is(id, String)
	--: is(width, Number); is(height, Number)
	--: is(ended, Function({ Optional(String) }, {}))
	local areas = {}
	--: is(areas, List(places.Area))
	for i, line in ipairs(LINES) do
		areas[i] = { x = math.floor(line.x * width / 100), y = math.floor(line.y * height / 100), width = math.ceil(line.w * width / 100), height = math.ceil(line.h * height / 100) }
	end
	local done = store.change({ "Read what is said" }, function()
		-- It may be gone by now.
		local page = store.thing(id)
		if not page or page.is_gone() then return end
		reading.put(store, page, "image", "line", areas, function(part, i)
			local line = LINES[i]
			part.set("text", line and line.text)
			part.set("order", i)
		end)
	end, ended)
	if done then ended(nil) end
end

return M
