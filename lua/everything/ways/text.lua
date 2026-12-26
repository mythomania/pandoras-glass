-- A text is what is written in it, and it's written in where it is. What is typed is in the file after a pause, and never over what
-- somebody else has written there meanwhile.
--
--   text(look) -> a Way. look(size) -> the look for that size of the letters
local changes = require("things.changes")
local fields = require("ui.field")
local hash = require("web.hash")
local invoking = require("actions.invoking")
local json = require("web.json")
local looks = require("ui.looks")
local results = require("results")
local things = require("ui.things")
local timers = require("ui.timer")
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

-- How much higher it is while it says what is wrong.
local TROUBLE = 96

local digested, digest_of_it = "", nil
--: is(digest_of_it, Optional(String))
-- The same text is asked for again and again.
local function digest(text)
	--: is(text, String)
	local known = digest_of_it
	if known and digested == text then return known end
	local new = hash.hex(hash.sha256(text))
	digested, digest_of_it = text, new
	return new
end
--: is_function(digest, { String }, { String })

local function is_middle(text, at)
	--: is(text, String)
	--: is(at, Number)
	local byte = text:byte(at + 1)
	return byte ~= nil and byte >= 128 and byte < 192
end

-- Puts another text there by replacing only what is different, so that the caret stays where it is in the rest.
local function replace_with(field, text)
	--: is(field, fields.Field)
	--: is(text, String)
	local on = field.on
	local old = on.text
	local from, most = 0, math.min(#old, #text)
	while from < most and old:byte(from + 1) == text:byte(from + 1) do from = from + 1 end
	while from > 0 and (is_middle(old, from) or is_middle(text, from)) do from = from - 1 end
	local after = 0
	while after < most - from and old:byte(#old - after) == text:byte(#text - after) do after = after + 1 end
	while after > 0 and is_middle(old, #old - after) do after = after - 1 end
	local to, by = #old - after, #text - #old
	local function moved(at)
		--: is(at, Number)
		if at <= from then return at end
		return at >= to and at + by or from
	end
	on:replace(from, to, text:sub(from + 1, #text - after), "set", moved(on.anchor), moved(on.caret))
	field:touched()
end
--: is_function(replace_with, { fields.Field, String }, {})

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
			local kept, scale, noted = around.kept, 1, changes.new()
			local saved = around.saved
			local own = type(saved) == "table" and saved.is == "object" and saved.fields or {} --: is(own, Map(String, json.Json))
			if type(own.scale) == "number" then scale = own.scale end
			-- How the file is written: with its mark, and with the ends of lines that are the same everywhere.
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
			local function bytes_of(text)
				--: is(text, String)
				return mark .. (ends == "\n" and text or text:gsub("\n", "\r\n"))
			end
			--: is_function(bytes_of, { String }, { String })
			-- given: what is in the file, as far as is known here. coming: what is being written into it. theirs: what somebody else has put there while something was typed here. Until the
			-- person says which of the two stays, nothing is written. trouble: why what is typed isn't in the file.
			local given, coming, theirs, trouble = shown_of(read.value), nil, nil, nil
			--: is(given, String); is(coming, Optional(String)); is(theirs, Optional(String)); is(trouble, Optional(String))
			local is_again, told_closed = false, nil
			--: is(is_again, Boolean); is(told_closed, Optional(Function({ Optional(way.Unsaved) }, {})))
			local timer = nil --: is(timer, Optional(timers.Timer))
			local field = nil --: is(field, Optional(fields.Field))
			local function typed() return field and field:text() or given end
			--: is_function(typed, {}, { String })
			local function wrong(why)
				--: is(why, Optional(String))
				if why == trouble then return end
				trouble = why
				noted:wrote("trouble")
			end
			-- Whoever closed it hears once nothing more is going to be written.
			local function settled()
				local tell = told_closed
				if not tell or coming then return end
				told_closed = nil
				local text = typed()
				if text == given then return tell(nil) end
				tell({ name = around.thing.name, content = bytes_of(text), why = trouble or "" })
			end
			local function conflict(text)
				--: is(text, String)
				theirs = text
				wrong("Something else has changed this file, too. What you typed is here, and not in the file.")
			end
			local write, look_again
			local function later()
				local before = timer
				if before then kept:timers():stop(before) end
				timer = kept:timers():after(PAUSE, function()
					timer = nil
					write()
				end)
			end
			write = function()
				local text = typed()
				if text == given or coming or theirs then return settled() end
				coming = text
				-- If this ends in the middle, the file is as it was, or as it is said here, and both were this program.
				around.note()
				around.replace(bytes_of(text), function(result)
					coming = nil
					-- Perhaps because it isn't any more what it was: then it depends on what is in it now.
					if result.is ~= "done" then return look_again(results.why(result)) end
					given = text
					wrong(nil)
					around.note()
					if is_again then
						is_again = false
						look_again(nil)
					end
					-- What was typed in the meantime.
					write()
				end)
			end
			--: is_function(write, {}, {})
			-- why: writing has just failed.
			look_again = function(why)
				--: is(why, Optional(String))
				if coming then
					is_again = true
					return
				end
				around.read_again(function(now)
					if coming then return end
					if now.is ~= "done" then
						wrong("Not in the file: " .. results.why(now))
						return settled()
					end
					if not is_text(now.value) then
						theirs = theirs or ""
						wrong("Something else has changed this file, and it isn't a text any more.")
						return settled()
					end
					local before_mark, before_ends = mark, ends
					local text, mine, on = shown_of(now.value), typed(), field
					if text == mine or mine == given then
						-- Nothing is here that isn't in the file.
						given, theirs = text, nil
						wrong(nil)
						if on and mine ~= text then replace_with(on, text) end
					elseif text ~= given then
						mark, ends = before_mark, before_ends
						conflict(text)
					elseif why then wrong("Not in the file: " .. why)
					else
						theirs = nil
						wrong(nil)
						return write()
					end
					settled()
				end)
			end
			--: is_function(look_again, { Optional(String) }, {})
			local on = kept:field("text", { text = given, multiline = true, now_ms = around.now_ms, changed = later })
			field = on
			-- Whether that was what the file had when it was here the last time: said as a hash, or in full by earlier versions.
			local function was(said, text)
				--: is(said, Optional(json.Json)); is(text, String)
				return type(said) == "string" and (said == text or said == digest(text))
			end
			--: is_function(was, { Optional(json.Json), String }, { Boolean })
			if on:text() ~= given then
				if was(own.given, given) or was(own.coming, given) then later()
				elseif was(own.given, on:text()) then replace_with(on, given)
				else conflict(given) end
			end
			local lines = 0
			for line in (given .. "\n"):gmatch("(.-)\n") do
				lines = lines + math.max(1, math.ceil(#line / LETTERS))
				if lines > 40 then break end
			end
			if own.given == nil then on.on:select(0, 0) end
			on:ask()
			told({ page = function()
				noted:read("scale")
				noted:read("trouble")
				local sheet, top, now = look(scale), {}, trouble
				--: is(top, List(things.Thing))
				if now then top[1] = { kind = "text", key = "trouble", look = sheet.trouble, text = now, live = "alert" } end
				if theirs then
					for _, id in ipairs({ "keep_mine", "take_theirs" }) do top[#top + 1] = { kind = "button", key = id, look = sheet.choice, text = around.label(id), press = function() around.run(id, { around.thing }) end } end
				end
				return { title = around.thing.name, look = sheet, top = top, main = { kind = "field", key = "text", label = around.thing.name, field = on } }
			end, size = function()
				noted:read("trouble")
				local high = lines * around.person.style(16).size * 1.5 + AROUND + (trouble and TROUBLE or 0)
				return WIDE, math.floor(math.max(LEAST_HIGH, math.min(MOST_HIGH, high)))
			end, close = function(tell)
				told_closed = tell
				local before = timer
				if before then kept:timers():stop(before) end
				timer = nil
				write()
			end, out = function()
				local out = { given = digest(given), scale = scale } --: is(out, Map(String, json.Json))
				local now = coming
				if now then out.coming = digest(now) end
				return { is = "object", fields = out }
			end, actions = function()
				local text, out = theirs, {}
				--: is(out, List(invoking.Action))
				if not text then return out end
				-- What isn't chosen is one step back.
				local function choose(is_mine)
					--: is(is_mine, Boolean)
					return function(_, context)
						--: is(context, invoking.Context)
						local mine = typed()
						given, theirs = text, nil
						on.on:set_text(text)
						if is_mine then on.on:set_text(mine) end
						on:touched()
						wrong(nil)
						around.note()
						write()
						context.finish()
					end
				end
				--: is_function(choose, { Boolean }, { Function({ invoking.Args, invoking.Context }, {}) })
				out[1] = { id = "keep_mine", needs = {}, run = choose(true) }
				out[2] = { id = "take_theirs", needs = {}, run = choose(false) }
				return out
			end, parts = way.no_parts,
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
				end, is_paper = true, looked = function() look_again(nil) end })
		end)
	end
	local own = { id = "text", shows = "files.file.File", open = open, small = small } --: is(own, way.Way)
	return own
end
