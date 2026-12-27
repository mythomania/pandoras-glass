-- Opens boards for everything.ways.board in a page: the computer reads the file (everything.board_views), and the page draws it. everything.opening_boards is the one for windows.
--
--   opening_boards({ palette, boards, side, file_of, image_of, let_go }) -> an Opener. boards(told): told(the BoardViews). file_of(thing) -> the File that it is, or nil
--     image_of, let_go: of in_page.parts
local board_carried = require("boards.board_carried")
local board_views = require("everything.board_views")
local board_way = require("everything.ways.board")
local carried = require("web.carried")
local color_choosers = require("ui.color_chooser")
local files = require("files.file")
local ids = require("boards.ids")
local json = require("web.json")
local paints = require("draw.paint")
local results = require("results")
local thing = require("everything.thing")

--: Options = { palette = List(color_choosers.Named), boards = Function({ Function({ board_views.BoardViews }, {}) }, {}), side = carried.Side, file_of = Function({ thing.Thing }, { Optional(files.File) }), image_of = Function({ String, Function({ Optional(paints.Image) }, {}) }, {}), let_go = Function({ paints.Image }, {}) }
--: Embedded = { image = Optional(paints.Image), why = String }

return function(o)
	--: is(o, Options)
	local kind = board_carried.Board(o.side)
	local opener = { palette = o.palette, new_id = function()
		-- The one for pages needs no bytes.
		return ids(function() return "" end)
	end, change = function(around, format, edits, told)
		local file = o.file_of(around.thing)
		if not file then return told(nil, {}, "it isn't a file") end
		-- The window only writes over a file that it has read.
		around.read_again(function(content)
			if content.is ~= "done" then return told(nil, {}, results.why(content)) end
			o.boards(function(there)
				there.change({ file = file, format = format, edits = edits }, function(result)
					if result.is ~= "done" then return told(nil, {}, results.why(result)) end
					told(result.value.content, result.value.unfit, nil)
				end)
			end)
		end)
	end, read = function(around, format, text, told)
		local steps, file = results.steps(), o.file_of(around.thing)
		if not file then
			told(nil, "it isn't a file")
			return function() end
		end
		o.boards(function(there)
			if steps.is_stopped() then return end
			steps.now(there.read({ file = file, text = text, format = format }, function(result)
				if result.is == "stopped" then return end
				if result.is ~= "done" then return told(nil, results.why(result)) end
				told(kind.read(json.read(result.value)), nil)
			end))
		end)
		return function() steps.running.stop() end
	end, pictures = function(told)
		local all, is_closed = {}, false --: is(all, Map(String, Embedded))
		return { picture = function(address)
			local known = all[address]
			if known then return known.image, known.why end
			local new = { image = nil, why = "" } --: is(new, Embedded)
			all[address] = new
			local function put(image)
				--: is(image, Optional(paints.Image))
				if is_closed then
					if image then o.let_go(image) end
					return
				end
				new.image, new.why = image, image and "" or "This picture can't be read."
				told()
			end
			--: is_function(put, { Optional(paints.Image) }, {})
			o.image_of(address, put)
			return nil, ""
		end, close = function()
			is_closed = true
			for _, one in pairs(all) do
				local image = one.image
				if image then o.let_go(image) end
			end
			all = {}
		end }
	end, small = nil } --: is(opener, board_way.Opener)
	return opener
end
