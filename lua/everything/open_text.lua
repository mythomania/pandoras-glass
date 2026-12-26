-- The text of a file while it's open, whichever Way shows it: what is typed is in the file once the person says so, and never over what somebody else has written there meanwhile. Until then it's kept with
-- all that can be undone (everything.written).
--
--   open_text.open(around, coloring, join, told): told(text), or told(nil) if it isn't a text, or is too long. coloring: which languages (writing.languages) can be highlighted, and what does that
--     join(base, mine, theirs) -> what both did to base; or nil if it isn't to be done without a person, and what to say then
--   text.field: what is typed (ui.field); begun: what the file had when it was opened; saved: what the Way's out() had besides, by name
--     page(sheet) -> the page with the text itself, in a fixed-width font if it's code
--     top(sheet) -> what is to be said and asked above it, as things of a page. is_troubled(): whether there is any of it
--     out(own) -> own with what this has to have again. closing(), unsaved(), close(told), actions(), history, looked(), reload(told): as those of a View
local changes = require("things.changes")
local colorers = require("writing.colorer")
local fields = require("ui.field")
local invoking = require("actions.invoking")
local json = require("web.json")
local languages = require("writing.languages")
local looks = require("ui.looks")
local results = require("results")
local text_files = require("everything.text_files")
local things = require("ui.things")
local way = require("everything.way")

local M = {}

--: Join = Function({ String, String, String }, { Optional(String), Optional(String) })
--: Coloring = { languages = List(languages.Language), colorer = colorers.Colorer }
--: Text = { field = fields.Field, begun = String, page = Function({ looks.Sheet }, { things.Page }), saved = Map(String, json.Json), top = Function({ looks.Sheet }, { List(things.Thing) }), is_troubled = Function({}, { Boolean }), out = Function({ Map(String, json.Json) }, { json.Json }), unsaved = Function({}, { Boolean }), closing = Function({}, {}), close = Function({ Function({}, {}) }, {}), actions = Function({}, { List(invoking.Action) }), history = way.History, looked = Function({}, {}), reload = Function({ Function({ Optional(String) }, {}) }, {}) }

-- More than anybody has written by hand, and than can be broken into lines at each letter that is typed.
local MOST_BYTES = 4 * 2 ^ 20
-- Languages for prose, which keep the usual font. TAB: in spaces.
local PROSE = { asciidoc = true, markdown = true, typst = true } --: is(PROSE, Map(String, Boolean))
local TAB = 4

local function open(around, coloring, join, told)
	--: is(around, way.Around); is(coloring, Coloring)
	--: is(join, Optional(Join)); is(told, Function({ Optional(Text) }, {}))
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
		local applying = nil --: is(applying, Optional(way.Applying))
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
		local function conflict(text, said)
			--: is(text, String); is(said, Optional(String))
			theirs = text
			wrong(said or "Another program changed this file. Your changes aren't saved.")
		end
		--: is_function(conflict, { String, Optional(String) }, {})
		local look_again
		local hearers = {} --: is(hearers, List(Function({ Optional(String) }, {})))
		-- is_once_more: it failed before.
		local function write(is_once_more)
			--: is(is_once_more, Boolean)
			local text = typed()
			if coming then return end
			if applying then
				local ok, why = applying.save(text_files.write(text, form))
				if not ok then return wrong(why) end
				given = text
				wrong(nil)
				around.note()
				around.say("Saved")
				is_said = true
				return
			end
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
				for _, hear in ipairs(heard) do hear(now.is ~= "done" and "Can't read the file." or nil) end
				if now.is ~= "done" then wrong("Can't read the file: " .. results.why(now))
				elseif not text_files.is_text(now.value) then
					theirs = theirs or ""
					wrong("Another program changed this file, and it's no longer text.")
				else
					local text, new_form = text_files.read(now.value)
					local mine, on = typed(), field
					if text == mine or mine == given then
						-- Nothing is here that isn't in the file.
						given, form, theirs = text, new_form, nil
						wrong(nil)
						if on then on:replace_with(text) end
					elseif text ~= given then
						local both, said = nil, nil --: is(both, Optional(String)); is(said, Optional(String))
						if join then both, said = join(given, mine, text) end
						if both and on then
							given, form, theirs = text, new_form, nil
							wrong(nil)
							on:replace_with(both)
							around.say("Merged with changes made by another program")
						else
							conflict(text, said)
						end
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
			if applying then applying.changed() end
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
			if was(own.given, on:text()) then on:replace_with(given) else conflict(given, nil) end
		end
		local language, outer = languages.of(coloring.languages, around.thing.name, on:text())
		if language then on:color(coloring.colorer.open(language.name, function() return on:text() end, outer and outer.name)) end
		local is_code = language ~= nil and not PROSE[language.name]
		local anchor, caret = own.anchor, own.caret
		if not (type(anchor) == "number" and type(caret) == "number" and on:select(anchor, caret)) and own.given == nil then on:select(0, 0) end
		local applied = around.applied
		if applied then
			local now = applied.open({ text = typed, set = function(text) on:replace_with(text) end })
			applying = now
			local held = now.held
			if held and on:text() == given then on:replace_with(held) end
			now.changed()
		end
		local function top(sheet)
			--: is(sheet, looks.Sheet)
			noted:read("trouble")
			local out, now = {}, trouble
			--: is(out, List(things.Thing))
			local why = applied and applied.problem()
			if why then out[1] = { kind = "text", key = "problem", look = sheet.trouble, text = why } end
			if now then out[#out + 1] = { kind = "text", key = "trouble", look = sheet.trouble, text = now, live = "alert" } end
			if theirs then
				for _, id in ipairs({ "keep_mine", "take_theirs" }) do out[#out + 1] = { kind = "button", key = id, look = sheet.choice, text = around.label(id), press = function() around.run(id, { around.thing }) end } end
			end
			return out
		end
		--: is_function(top, { looks.Sheet }, { List(things.Thing) })
		told({ field = on, begun = given, saved = own, top = top, page = function(sheet)
			return { title = around.thing.name, look = sheet, top = top(sheet), main = { kind = "field", key = "text", label = around.thing.name, field = on, letters = is_code and "fixed" or nil, tab = is_code and TAB or nil } }
		end, is_troubled = function()
			noted:read("trouble")
			return trouble ~= nil
		end, closing = function()
			if applying and applying.close(theirs == nil) then given = typed() end
			applying = nil
		end, close = function(tell)
			told_closed = tell
			on:color(nil)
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
			if applied and typed() ~= given and applied.problem() then
				add("copy_changes", function()
					local offered, gone = applied.copied(given, typed())
					if not offered then return around.say("Can't copy the changes: the text has an error.") end
					around.copy(offered)
					around.say(#gone == 0 and "Copied the changes" or "Copied the changes. Also delete there: " .. table.concat(gone, ", "))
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
--: is_function(open, { way.Around, Coloring, Optional(Join), Function({ Optional(Text) }, {}) }, {})

M.open = open

return M
