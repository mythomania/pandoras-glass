-- A text is what is written in it, and it's written in where it is. What is typed is in the file after a pause.
--
--   text(look) -> a Way. look(size) -> the look for that size of the letters
local changes = require("things.changes")
local fields = require("ui.field")
local json = require("web.json")
local looks = require("ui.looks")
local results = require("results")
local timers = require("ui.timer")
local values = require("web.values")
local way = require("everything.way")

-- ms.
local PAUSE = 600
-- More than anybody has written by hand, and than can be broken into lines at each letter that is typed.
local MOST_BYTES = 4 * 2 ^ 20
-- Logical pixels, and about how many letters are in a line of that width.
local WIDE, LEAST_HIGH, MOST_HIGH, LETTERS, AROUND = 520, 96, 640, 62, 40
local SMALL_LETTERS = 220
local MARK = "\239\187\191"

local function is_text(bytes)
	--: is(bytes, String)
	return json.is_utf8(bytes) and not bytes:find("[%z\1-\8\14-\26\28-\31]")
end

return function(look)
	--: is(look, Function({ Number }, { looks.Sheet }))
	local function small(begins, _, _, told)
		--: is(begins, String)
		--: is(told, Function({ Optional(way.Small) }, {}))
		-- The last letter may go on after what was read.
		local text = begins:gsub("[\192-\255][\128-\191]*$", "")
		if #begins < way.BEGINS then text = begins end
		if text == "" or not is_text(text) then return told(nil) end
		told({ text = #text > SMALL_LETTERS and text:sub(1, SMALL_LETTERS):gsub("[\192-\255]?[\128-\191]*$", "") .. "…" or text })
	end
	local function open(around, told)
		--: is(around, way.Around)
		--: is(told, Function({ Optional(way.View) }, {}))
		local size = around.part.value.size_bytes
		if type(size) == "number" and size > MOST_BYTES then return told(nil) end
		around.read(function(read)
			if read.is ~= "done" or not is_text(read.value) then return told(nil) end
			local kept, reach, scale, noted = around.kept, around.reach, 1, changes.new()
			local saved = around.saved
			local own = type(saved) == "table" and saved.is == "object" and saved.fields or {} --: is(own, Map(String, json.Json))
			if type(own.scale) == "number" then scale = own.scale end
			-- What is in the file as far as is known here, as it's shown: without its mark, and with the ends of lines that are the same everywhere.
			local mark, ends = "", "\n"
			local function shown_of(bytes)
				--: is(bytes, String)
				mark = bytes:sub(1, 3) == MARK and MARK or ""
				local text = bytes:sub(#mark + 1)
				local _, crlf = text:gsub("\r\n", "")
				local _, lf = text:gsub("\n", "")
				ends = crlf > 0 and crlf == lf and "\r\n" or "\n"
				if ends == "\r\n" then text = text:gsub("\r\n", "\n") end
				return text
			end
			--: is_function(shown_of, { String }, { String })
			local given, file_at, is_writing, is_closed = shown_of(read.value), around.part.at, false, false
			--: is(given, String); is(file_at, String)
			local timer = nil --: is(timer, Optional(timers.Timer))
			local field = nil --: is(field, Optional(fields.Field))
			local write
			local function later()
				local before = timer
				if before then kept:timers():stop(before) end
				timer = kept:timers():after(PAUSE, function()
					timer = nil
					write(false)
				end)
			end
			-- is_again: the file here was told before somebody has done something to it, so it was looked at anew.
			write = function(is_again)
				--: is(is_again, Boolean)
				local text = field and field:text() or given
				if text == given or is_writing then return end
				is_writing = true
				local bytes = mark .. (ends == "\n" and text or text:gsub("\n", "\r\n"))
				reach.call(file_at, "replace", bytes, function(replaced)
					is_writing = false
					if replaced.is == "done" then
						given = text
						local value = replaced.value.value
						local at = type(value) == "table" and value.is == "object" and value.fields.at or nil
						-- Only this one knows that what was changed was changed here.
						if type(at) == "string" then file_at = at end
						around.keep()
						return write(false)
					end
					if is_again then return around.say("Not written into the file: " .. results.why(replaced)) end
					-- It's written over only if there is still in it what is known here.
					reach.find(around.thing.at, function(found)
						if found.is ~= "done" then return around.say("Not written into the file: " .. results.why(found)) end
						file_at = around.part.at
						reach.call(file_at, "read", nil, function(now)
							local value = now.is == "done" and now.value.value or nil
							if type(value) ~= "string" then return around.say("Not written into the file: it can't be read any more.") end
							if shown_of(value) ~= given then return around.say("Something else has changed the file. What you typed is here, and not in the file.") end
							write(true)
						end)
					end)
				end)
			end
			--: is_function(write, { Boolean }, {})
			local on = kept:field("text", { text = given, multiline = true, now_ms = around.now_ms, changed = later })
			field = on
			if type(own.given) == "string" and own.given ~= given and on:text() ~= own.given and on:text() ~= given then
				around.say("Something else has changed the file. What you typed is here, and not in the file.")
			elseif type(own.given) == "string" and on:text() == own.given and on:text() ~= given then
				on.on:set_text(given)
				on:touched()
			elseif on:text() ~= given then later() end
			local lines = 0
			for line in (given .. "\n"):gmatch("(.-)\n") do
				lines = lines + math.max(1, math.ceil(#line / LETTERS))
				if lines > 40 then break end
			end
			if own.given == nil then on.on:select(0, 0) end
			on:ask()
			told({ page = function()
				noted:read("scale")
				return { title = around.thing.name, look = look(scale), top = {}, main = { kind = "field", key = "text", label = around.thing.name, field = on } }
			end, size = function()
				local high = lines * around.person.style(16).size * 1.5 + AROUND
				return WIDE, math.floor(math.max(LEAST_HIGH, math.min(MOST_HIGH, high)))
			end, close = function()
				is_closed = true
				local before = timer
				if before then kept:timers():stop(before) end
				write(false)
			end, out = function() return { is = "object", fields = { given = given, scale = scale } } end, actions = way.no_actions, parts = way.no_parts,
				history = { text = "typing", can = function(is_forth)
					on:shown()
					return #(is_forth and on.on.undone or on.on.done) > 0
				end, step = function(is_forth)
					if is_forth then on.on:redo() else on.on:undo() end
					on:touched()
				end }, zoom = function(by)
					scale = math.max(0.5, math.min(4, scale * by))
					noted:wrote("scale")
					around.keep()
				end, is_paper = true, looked = function()
					if is_writing or is_closed then return end
					reach.find(around.thing.at, function(found)
						if found.is ~= "done" or is_writing or is_closed then return end
						reach.call(around.part.at, "read", nil, function(now)
							local value = now.is == "done" and now.value.value or nil
							if type(value) ~= "string" or is_writing or is_closed or timer then return end
							local text = shown_of(value)
							if text == given or on:text() ~= given then return end
							given, file_at = text, around.part.at
							on.on:set_text(text)
							on:touched()
						end)
					end)
				end })
		end)
	end
	local own = { id = "text", shows = "files.file.File", open = open, small = small } --: is(own, way.Way)
	return own
end
