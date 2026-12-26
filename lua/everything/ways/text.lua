-- A text is what is written in it. What is typed is in the file once the person says so, and never over what somebody else has written there meanwhile. Until then it's kept with all that can be undone
-- (everything.written).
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
local way = require("everything.way")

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
-- The last letter may go on after what was read.
local function whole_letters(begins) return #begins < way.BEGINS and begins or (begins:gsub("[\192-\255][\128-\191]*$", "")) end
--: is_function(whole_letters, { String }, { String })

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
		local text = whole_letters(begins)
		if text == "" or not is_text(text) then return told(nil) end
		told({ text = #text > SMALL_LETTERS and text:sub(1, SMALL_LETTERS):gsub("[\192-\255]?[\128-\191]*$", "") .. "…" or text })
	end
	local function open(around, told)
		--: is(around, way.Around)
		--: is(told, Function({ Optional(way.View) }, {}))
		local size = around.part.value.size_bytes
		if type(size) == "number" and size > MOST_BYTES then return told(nil) end
		around.begins(function(begins) if begins.is ~= "done" or not is_text(whole_letters(begins.value)) then return told(nil) end around.read(function(read)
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
			-- person says which of the two stays, nothing is written. trouble: why what was to be saved isn't in the file.
			local given, coming, theirs, trouble = shown_of(read.value), nil, nil, nil
			--: is(given, String); is(coming, Optional(String)); is(theirs, Optional(String)); is(trouble, Optional(String))
			-- is_said: that it's saved is still to be read.
			local is_again, is_said, told_closed = false, false, nil
			--: is(is_again, Boolean); is(is_said, Boolean); is(told_closed, Optional(Function({}, {})))
			local field = nil --: is(field, Optional(fields.Field))
			local function typed() return field and field:text() or given end
			--: is_function(typed, {}, { String })
			local function wrong(why)
				--: is(why, Optional(String))
				trouble = why
				noted:wrote("trouble")
			end
			-- Whoever closed it hears once nothing more is going to be written.
			local function settled()
				local tell = told_closed
				if not tell or coming then return end
				told_closed = nil
				tell()
			end
			local function conflict(text)
				--: is(text, String)
				theirs = text
				wrong("Something else has changed this file, too. What you typed is here, and not in the file.")
			end
			local look_again
			local hearers = {} --: is(hearers, List(Function({ Optional(String) }, {})))
			-- is_once_more: it failed before.
			local function write(is_once_more)
				--: is(is_once_more, Boolean)
				local text = typed()
				if coming then return end
				coming = text
				-- If this ends in the middle, the file is as it was, or as it is said here, and both were this program.
				around.note()
				around.replace(bytes_of(text), function(result)
					coming = nil
					-- Perhaps because it isn't any more what it was: then it depends on what is in it now.
					if result.is ~= "done" then return look_again(results.why(result), is_once_more) end
					given = text
					wrong(nil)
					around.note()
					if not told_closed then around.say("Saved") end
					is_said = true
					if is_again then
						is_again = false
						look_again(nil, false)
					end
					settled()
				end)
			end
			--: is_function(write, { Boolean }, {})
			-- why: writing has just failed.
			look_again = function(why, is_once_more)
				--: is(why, Optional(String)); is(is_once_more, Boolean)
				if coming then
					is_again = true
					return
				end
				around.read_again(function(now)
					if coming then
						is_again = true
						return
					end
					local heard = hearers
					hearers = {}
					for _, hear in ipairs(heard) do hear(now.is ~= "done" and "It can't be read." or nil) end
					if now.is ~= "done" then wrong("The file can't be read any more: " .. results.why(now))
					elseif not is_text(now.value) then
						theirs = theirs or ""
						wrong("Something else has changed this file, and it isn't a text any more.")
					else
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
						elseif why then
							-- What it had is there under another address, such as after it was moved.
							if not is_once_more then return write(true) end
							wrong("Not saved: " .. why)
						else
							theirs = nil
							wrong(nil)
						end
					end
					settled()
				end)
			end
			--: is_function(look_again, { Optional(String), Boolean }, {})
			local on = kept:field("text", { text = given, multiline = true, now_ms = around.now_ms, changed = function()
				noted:wrote("unsaved")
				if is_said then
					is_said = false
					around.say("")
				end
			end })
			field = on
			-- Whether that was what the file had when it was here the last time: said as a hash, or in full by earlier versions.
			local function was(said, text)
				--: is(said, Optional(json.Json)); is(text, String)
				return type(said) == "string" and (said == text or said == digest(text))
			end
			--: is_function(was, { Optional(json.Json), String }, { Boolean })
			if on:text() ~= given and not was(own.given, given) and not was(own.coming, given) then
				if was(own.given, on:text()) then replace_with(on, given) else conflict(given) end
			end
			local anchor, caret = own.anchor, own.caret
			local function is_place(at)
				--: is(at, Number)
				return at >= 0 and at <= #on:text() and at % 1 == 0 and not is_middle(on:text(), at)
			end
			if type(anchor) == "number" and type(caret) == "number" and is_place(anchor) and is_place(caret) then on.on:select(anchor, caret)
			elseif own.given == nil then on.on:select(0, 0) end
			local lines = 0
			for line in (given .. "\n"):gmatch("(.-)\n") do
				lines = lines + math.max(1, math.ceil(#line / LETTERS))
				if lines > 40 then break end
			end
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
				settled()
			end, unsaved = function()
				noted:read("unsaved")
				noted:read("trouble")
				return typed() ~= given
			end, out = function()
				local out = { given = digest(given), scale = scale, anchor = on.on.anchor, caret = on.on.caret } --: is(out, Map(String, json.Json))
				local now = coming
				if now then out.coming = digest(now) end
				return { is = "object", fields = out }
			end, actions = function()
				local text, out = theirs, {}
				--: is(out, List(invoking.Action))
				local function add(id, run)
					--: is(id, String); is(run, Function({}, {}))
					out[#out + 1] = { id = id, needs = {}, run = function(_, context)
						run()
						context.finish()
					end }
				end
				if text then
					-- What isn't chosen is one step back.
					local function choose(is_mine)
						--: is(is_mine, Boolean)
						local mine = typed()
						given, theirs = text, nil
						on.on:set_text(text)
						if is_mine then on.on:set_text(mine) end
						on:touched()
						wrong(nil)
						around.note()
						if is_mine then write(false) end
					end
					add("keep_mine", function() choose(true) end)
					add("take_theirs", function() choose(false) end)
				elseif typed() ~= given then
					add("save", function() write(false) end)
					add("discard", function()
						replace_with(on, given)
						around.note()
					end)
				end
				if typed() ~= given then add("save_copy", function() around.add(around.thing.name, bytes_of(typed())) end) end
				return out
			end, history = { text = "typing", can = function(is_forth)
					on:shown()
					return #(is_forth and on.on.undone or on.on.done) > 0
				end, step = function(is_forth)
					if is_forth then on.on:redo() else on.on:undo() end
					on:touched()
				end }, zoom = function(by)
					scale = math.max(0.5, math.min(4, scale * by))
					noted:wrote("scale")
					around.keep()
				end, is_paper = true, looked = function() look_again(nil, false) end, reload = function(done)
				hearers[#hearers + 1] = done
				look_again(nil, false)
			end })
		end) end)
	end
	local own = { id = "text", shows = "files.file.File", open = open, small = small } --: is(own, way.Way)
	return own
end
