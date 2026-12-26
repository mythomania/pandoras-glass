-- The text of a file while it's open, whichever Way shows it: what is typed is in the file once the person says so, and never over what somebody else has written there meanwhile. Until then it's kept with
-- all that can be undone (everything.written).
--
--   open_text.open(around, told): told(text), or told(nil) if it isn't a text, or more than is shown as one
--   text.field: what is typed (ui.field); begun: what the file had when it was opened; saved: what the Way's out() had besides, by name
--     top(sheet) -> what is to be said and asked above it, as things of a page. is_troubled(): whether there is any of it
--     out(own) -> own with what this has to have again. unsaved(), close(told), actions(), history, looked(), reload(told): as those of a View
local changes = require("things.changes")
local fields = require("ui.field")
local invoking = require("actions.invoking")
local json = require("web.json")
local looks = require("ui.looks")
local results = require("results")
local text_files = require("everything.text_files")
local things = require("ui.things")
local way = require("everything.way")

local M = {}

--: Text = { field = fields.Field, begun = String, saved = Map(String, json.Json), top = Function({ looks.Sheet }, { List(things.Thing) }), is_troubled = Function({}, { Boolean }), out = Function({ Map(String, json.Json) }, { json.Json }), unsaved = Function({}, { Boolean }), close = Function({ Function({}, {}) }, {}), actions = Function({}, { List(invoking.Action) }), history = way.History, looked = Function({}, {}), reload = Function({ Function({ Optional(String) }, {}) }, {}) }

-- More than anybody has written by hand, and than can be broken into lines at each letter that is typed.
local MOST_BYTES = 4 * 2 ^ 20

local function open(around, told)
	--: is(around, way.Around)
	--: is(told, Function({ Optional(Text) }, {}))
	local size = around.part.value.size_bytes
	if type(size) == "number" and size > MOST_BYTES then return told(nil) end
	around.begins(function(begins) if begins.is ~= "done" or not text_files.is_text(text_files.whole_letters(begins.value, way.BEGINS)) then return told(nil) end around.read(function(read)
		if read.is ~= "done" or not text_files.is_text(read.value) then return told(nil) end
		local kept, noted = around.kept, changes.new()
		local saved = around.saved
		local own = type(saved) == "table" and saved.is == "object" and saved.fields or {} --: is(own, Map(String, json.Json))
		-- given: what is in the file, as far as is known here. coming: what is being written into it. theirs: what somebody else has put there while something was typed here. Until the
		-- person says which of the two stays, nothing is written. trouble: why what was to be saved isn't in the file.
		local given, form = text_files.read(read.value)
		local coming, theirs, trouble = nil, nil, nil
		--: is(coming, Optional(String)); is(theirs, Optional(String)); is(trouble, Optional(String))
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
			around.replace(text_files.write(text, form), function(result)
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
				elseif not text_files.is_text(now.value) then
					theirs = theirs or ""
					wrong("Something else has changed this file, and it isn't a text any more.")
				else
					local text, new_form = text_files.read(now.value)
					local mine, on = typed(), field
					if text == mine or mine == given then
						-- Nothing is here that isn't in the file.
						given, form, theirs = text, new_form, nil
						wrong(nil)
						if on then on:replace_with(text) end
					elseif text ~= given then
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
		local on = kept:field("text", { text = given, multiline = true, can_change = around.part.can.replace == true, now_ms = around.now_ms, changed = function()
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
			return type(said) == "string" and (said == text or said == text_files.digest(text))
		end
		--: is_function(was, { Optional(json.Json), String }, { Boolean })
		if on:text() ~= given and not was(own.given, given) and not was(own.coming, given) then
			if was(own.given, on:text()) then on:replace_with(given) else conflict(given) end
		end
		local anchor, caret = own.anchor, own.caret
		if not (type(anchor) == "number" and type(caret) == "number" and on:select(anchor, caret)) and own.given == nil then on:select(0, 0) end
		local function top(sheet)
			--: is(sheet, looks.Sheet)
			noted:read("trouble")
			local out, now = {}, trouble
			--: is(out, List(things.Thing))
			if now then out[1] = { kind = "text", key = "trouble", look = sheet.trouble, text = now, live = "alert" } end
			if theirs then
				for _, id in ipairs({ "keep_mine", "take_theirs" }) do out[#out + 1] = { kind = "button", key = id, look = sheet.choice, text = around.label(id), press = function() around.run(id, { around.thing }) end } end
			end
			return out
		end
		--: is_function(top, { looks.Sheet }, { List(things.Thing) })
		told({ field = on, begun = given, saved = own, top = top, is_troubled = function()
			noted:read("trouble")
			return trouble ~= nil
		end, close = function(tell)
			told_closed = tell
			settled()
		end, unsaved = function()
			noted:read("unsaved")
			noted:read("trouble")
			return typed() ~= given
		end, out = function(out)
			--: is(out, Map(String, json.Json))
			out.given = text_files.digest(given)
			out.anchor, out.caret = on:selection()
			local now = coming
			if now then out.coming = text_files.digest(now) end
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
					on:replace_with(given)
					around.note()
				end)
			end
			if typed() ~= given then add("save_copy", function() around.add(around.thing.name, text_files.write(typed(), form)) end) end
			return out
		end, history = { text = "typing", can = function(is_forth)
			return on:can_step(is_forth)
		end, step = function(is_forth) on:step(is_forth) end }, looked = function() look_again(nil, false) end, reload = function(done)
			hearers[#hearers + 1] = done
			look_again(nil, false)
		end })
	end) end)
end
--: is_function(open, { way.Around, Function({ Optional(Text) }, {}) }, {})

M.open = open

return M
