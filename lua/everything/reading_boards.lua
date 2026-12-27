-- Reads boards for other devices (everything.board_views).
--
--   reading_boards({ tools, readers, side }) -> a BoardViews. tools: of results. readers: boards.reader's, by format. side: of the device
local board_carried = require("boards.board_carried")
local board_views = require("everything.board_views")
local carried = require("web.carried")
local json = require("web.json")
local opening_boards = require("everything.opening_boards")
local readers = require("boards.reader")
local results = require("results")

--: Options = { tools = opening_boards.Tools, readers = Map(String, readers.Reader), side = carried.Side }

-- Each is read whole into memory.
local MOST, AGAIN_MS = 4, 1000

return function(o)
	--: is(o, Options)
	local count, kind = 0, board_carried.Item(o.side)
	local own = { change = function(what, told)
		local reader = o.readers[what.format]
		if not reader or count >= MOST then
			local no = { is = "not now", why = "Too many boards are being read.", again_in_ms = AGAIN_MS } --: is(no, results.Result(board_views.Changed))
			local unknown = results.failed("This kind of board isn't known.") --: is(unknown, results.Result(board_views.Changed))
			return results.later(o.tools, told, reader and no or unknown)
		end
		count = count + 1
		local steps, stop, is_over = results.steps(), function() end, false --: is(stop, Function({}, {}))
		local function finish(result)
			--: is(result, results.Result(board_views.Changed))
			if is_over then return end
			is_over, count = true, count - 1
			told(result)
		end
		--: is_function(finish, { results.Result(board_views.Changed) }, {})
		steps.now(what.file.read(function(content)
			if is_over then return end
			if content.is ~= "done" then return finish(content) end
			stop = opening_boards.changed(o.tools, reader, content.value, what.edits, function(new, unfit, why)
				if not new then return finish(results.failed(why or "This board can't be written.")) end
				local out = { content = new, unfit = unfit } --: is(out, board_views.Changed)
				finish(results.done(out))
			end)
		end))
		return { stop = function()
			stop()
			steps.running.stop()
			finish({ is = "stopped" })
		end }
	end, read = function(what, told)
		local reader = o.readers[what.format]
		if not reader then
			local unknown = results.failed("This kind of board isn't known.") --: is(unknown, results.Result(String))
			return results.later(o.tools, told, unknown)
		end
		if count >= MOST then
			local later = { is = "not now", why = "Too many boards are being read.", again_in_ms = AGAIN_MS } --: is(later, results.Result(String))
			return results.later(o.tools, told, later)
		end
		count = count + 1
		local stop, is_over = function() end, false --: is(stop, Function({}, {}))
		local function finish(result)
			--: is(result, results.Result(String))
			if is_over then return end
			is_over, count = true, count - 1
			stop()
			told(result)
		end
		--: is_function(finish, { results.Result(String) }, {})
		local function read(content)
			--: is(content, String)
			local written, trouble = nil, nil --: is(written, Optional(String)); is(trouble, Optional(String))
			stop = opening_boards.sliced(o.tools, function(pause)
				local file, why = reader.read(content, pause)
				if not file then
					trouble = why
					return
				end
				local items = {} --: is(items, List(String))
				for i, one in ipairs(file.board.items) do
					items[i] = kind.write(one, "")
					pause()
				end
				local holds = {} --: is(holds, List(String))
				for i, one in ipairs(file.board.holds) do holds[i] = json.any_text(one) end
				local background = file.board.background
				written = '{"items":[' .. table.concat(items, ",") .. '],"holds":[' .. table.concat(holds, ",") .. "]" .. (background and ',"background":' .. json.any_text(background) or "") .. "}"
			end, function() if written then finish(results.done(written)) else finish(results.failed(trouble or "This board can't be read.")) end end)
		end
		--: is_function(read, { String }, {})
		local text = what.text
		if text then read(text) else
			local running = what.file.read(function(content)
				if is_over then return end
				if content.is == "done" then read(content.value) else finish(content) end
			end)
			if not is_over and count > 0 then
				local before = stop
				stop = function()
					before()
					running.stop()
				end
			end
		end
		return { stop = function() finish({ is = "stopped" }) end }
	end } --: is(own, board_views.BoardViews)
	return own
end
