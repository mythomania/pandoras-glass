-- The text of a file while it's open, whichever Way shows it: what is typed is in the file once the person says so, and never over what somebody else has written there meanwhile. Until then it's kept with
-- all that can be undone (everything.written).
--
--   open_text.open(around, coloring, join, told, encoding): told(text), or told(nil) if it isn't a text, or is too long. coloring: which languages (writing.languages) can be highlighted, and what does that;
--     language: the person's, by which an encoding is guessed. encoding: an everything.encoded that others use, too; nil: one of its own
--     join(base, mine, theirs) -> what both did to base; or nil if it isn't to be done without a person, and what to say then
--   text.field: what is typed (ui.field); begun: what the file had when it was opened; saved: what the Way's out() had besides, by name
--     page(sheet, more) -> the page with `more` above and the text itself, in a fixed-width font if it's code
--     top(sheet) -> what is to be said and asked above it, as things of a page. is_troubled(): whether there is any of it
--     bytes(), file_bytes(): what the file would have if this were saved, and what it has. now(file, mine): these two, as bytes, are what the file has and what is here now, such as after another view changed them.
--       Both are in UTF-8, whatever is in the file. recoded(): the encoding is another one now
--       is_settled(): nothing is being written, and nobody else has changed the file
--     out(own) -> own with what this has to have again. closing(), unsaved(), close(told), actions(), history, looked(), reload(told): as those of a View
local changes = require("things.changes")
local colorers = require("writing.colorer")
local encoded = require("everything.encoded")
local fields = require("ui.field")
local invoking = require("actions.invoking")
local json = require("web.json")
local languages = require("writing.languages")
local looks = require("ui.looks")
local results = require("results")
local pieces = require("text.pieces")
local text_files = require("everything.text_files")
local things = require("ui.things")
local typing = require("ui.typing")
local way = require("everything.way")

local M = {}

--: Join = Function({ String, String, String }, { Optional(String), Optional(String) })
--: Coloring = { languages = List(languages.Language), colorer = colorers.Colorer, language = Optional(String) }
--: Text = { field = fields.Field, begun = String, page = Function({ looks.Sheet, List(things.Thing) }, { things.Page }), saved = Map(String, json.Json), top = Function({ looks.Sheet }, { List(things.Thing) }), is_troubled = Function({}, { Boolean }), out = Function({ Map(String, json.Json) }, { json.Json }), bytes = Function({}, { String }), file_bytes = Function({}, { String }), now = Function({ String, String }, {}), is_settled = Function({}, { Boolean }), recoded = Function({}, {}), unsaved = Function({}, { Boolean }), closing = Function({}, {}), close = Function({ Function({}, {}) }, {}), actions = Function({}, { List(invoking.Action) }), history = way.History, looked = Function({}, {}), reload = Function({ Function({ Optional(String) }, {}) }, {}) }

-- It is several times in memory while it's opened and compared, and takes about 2 s to open. Everything done to it after that takes as long as in a short one.
local MOST_BYTES = 100 * 2 ^ 20
-- Languages for prose, which keep the usual font. TAB: in spaces.
local PROSE = { asciidoc = true, markdown = true, typst = true } --: is(PROSE, Map(String, Boolean))
local TAB = 4

local function open(around, coloring, join, told, given_encoding)
	--: is(given_encoding, Optional(encoded.Encoded))
	--: is(around, way.Around); is(coloring, Coloring)
	--: is(join, Optional(Join)); is(told, Function({ Optional(Text) }, {}))
	local size = around.part.value.size_bytes
	if type(size) == "number" and size > MOST_BYTES then return told(nil) end
	around.begins(function(begins) if begins.is ~= "done" or not text_files.recognized(begins.value, coloring.language, way.BEGINS) then return told(nil) end
		local saved = around.saved
		local own = type(saved) == "table" and saved.is == "object" and saved.fields or {} --: is(own, Map(String, json.Json))
		local encoding = given_encoding or encoded.new({ around = around, language = coloring.language, saved = own }) encoding.read(function(read)
		if read.is ~= "done" or not text_files.is_text(read.value) then return told(nil) end
		local kept, noted = around.kept, changes.new()
		-- given: what is in the file, as far as is known here. coming: what is being written into it. theirs: what somebody else has put there while something was typed here. Until the
		-- person says which of the two stays, nothing is written. trouble: why what was to be saved isn't in the file.
		local given, form = text_files.read(read.value)
		local coming, theirs, trouble = nil, nil, nil
		--: is(coming, Optional(String)); is(theirs, Optional(String)); is(trouble, Optional(String))
		-- is_said: that it's saved is still to be read.
		-- starts_over: it reads otherwise now, so nothing that was done to it can be undone.
		local is_again, is_said, starts_over, told_closed = false, false, false, nil
		--: is(is_again, Boolean); is(is_said, Boolean); is(starts_over, Boolean); is(told_closed, Optional(Function({}, {})))
		local field = nil --: is(field, Optional(fields.Field))
		local applying = nil --: is(applying, Optional(way.Applying))
		local function typed() return field and field:text() or given end
		--: is_function(typed, {}, { String })
		-- given in pieces, which it shares with what is typed as far as possible, so that comparing the two is cheap.
		local in_file, is_comparing = fields.version(given), false --: is(is_comparing, Boolean)
		-- The colors of an earlier version of the text; nil: it has none.
		local colors_of = nil --: is(colors_of, Optional(Function({ String }, { Optional(colorers.Colored) })))
		local function show_difference()
			local on = field
			if not on then return end
			-- Until the person has decided, theirs is what the file has.
			local text, content = given, in_file
			if theirs then text, content = theirs, fields.version(theirs) end
			on:compare(content, nil, colors_of and colors_of(text) or nil)
		end
		local function now_given(text, content)
			--: is(text, String); is(content, Optional(pieces.Pieces))
			given, in_file = text, content or fields.version(text)
			if is_comparing then show_difference() end
		end
		--: is_function(now_given, { String, Optional(pieces.Pieces) }, {})
		local function is_changed() return field ~= nil and not field:is_at(in_file) end
		--: is_function(is_changed, {}, { Boolean })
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
			if is_comparing then show_difference() end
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
				now_given(text, field and field:version())
				wrong(nil)
				around.note()
				around.say("Saved")
				is_said = true
				return
			end
			coming = text
			local content = field and field:version()
			-- If this ends in the middle, the file is as it was, or as it is said here, and both were this program.
			around.note()
			encoding.replace(text_files.write(text, form), function(result)
				coming = nil
				-- Perhaps because it isn't any more what it was: then it depends on what is in it now.
				if result.is ~= "done" then return look_again(results.why(result), is_once_more) end
				now_given(text, content)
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
			encoding.read_again(function(now)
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
						form, theirs = new_form, nil
						wrong(nil)
						if on and starts_over then
							on.on:start_over(text)
							on:touched()
						elseif on and mine ~= text then on:replace_with(text) end
						starts_over = false
						now_given(text, on and on:version())
					elseif text ~= given then
						local both, said = nil, nil --: is(both, Optional(String)); is(said, Optional(String))
						if join then both, said = join(given, mine, text) end
						if both and on then
							form, theirs = new_form, nil
							now_given(text, nil)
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
						if is_comparing then show_difference() end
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
		-- What the two share isn't compared.
		if on:text() == given then in_file = on:version() end
		-- Whether that was what the file had when it was here the last time: said as a hash, or in full by earlier versions.
		local function was(said, text)
			--: is(said, Optional(json.Json)); is(text, String)
			return type(said) == "string" and (said == text or text_files.is_digest_of(said, text))
		end
		--: is_function(was, { Optional(json.Json), String }, { Boolean })
		if on:text() ~= given and not was(own.given, given) and not was(own.coming, given) then
			if was(own.given, on:text()) then on:replace_with(given) else conflict(given, nil) end
		end
		local language, outer = languages.of(coloring.languages, around.thing.name, on:text())
		if language then
			local name, around_it = language.name, outer and outer.name
			on:color(coloring.colorer.open(name, function() return on:text() end, around_it))
			colors_of = function(text)
				--: is(text, String)
				return coloring.colorer.open(name, function() return text end, around_it)
			end
		end
		local is_code = language ~= nil and not PROSE[language.name]
		if language and is_code then
			local code = { line = language.line, around = language.around, indent = nil } --: is(code, fields.Code)
			on:write_as(code)
		end
		local folding, folds = on.folding, own.folds
		-- Only where the text is what it was then.
		if folding and type(folds) == "table" and folds.is == "list" and own.shown == text_files.digest(on:text()) then
			local these = {} --: is(these, List(Number))
			for _, at in ipairs(folds.items) do if type(at) == "number" then these[#these + 1] = at end end
			folding:back(these)
		else end
		local anchor, caret = own.anchor, own.caret
		if not (type(anchor) == "number" and type(caret) == "number" and on:select(anchor, caret)) and own.given == nil then on:select(0, 0) end
		-- What differs from the file, shown in the text itself.
		local function compare(so)
			--: is(so, Boolean)
			is_comparing = so
			if so then show_difference() else on:compare(nil) end
			-- What has the caret is never folded.
			if so then on:go_to_change() end
			noted:wrote("unsaved")
		end
		--: is_function(compare, { Boolean }, {})
		if own.compares == true and is_changed() then
			is_comparing = true
			show_difference()
		end
		local function recoded()
			starts_over = true
			look_again(nil, false)
		end
		if not given_encoding then encoding.on(recoded, is_changed) end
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
			local out, now = encoding.top(sheet.trouble), trouble --: is(out, List(things.Thing))
			local why = applied and applied.problem()
			if why then out[#out + 1] = { kind = "text", key = "problem", look = sheet.trouble, text = why } end
			if now then out[#out + 1] = { kind = "text", key = "trouble", look = sheet.trouble, text = now, live = "alert" } end
			if theirs then
				for _, id in ipairs({ "keep_mine", "take_theirs" }) do out[#out + 1] = { kind = "button", key = id, look = sheet.choice, text = around.label(id), press = function() around.run(id, { around.thing }) end } end
			end
			if now and encoding.is_other() and is_changed() then out[#out + 1] = { kind = "button", key = "save_as_utf8", look = sheet.choice, text = around.label("save_as_utf8"), press = function() around.run("save_as_utf8", { around.thing }) end } end
			return out
		end
		--: is_function(top, { looks.Sheet }, { List(things.Thing) })
		told({ field = on, begun = given, saved = own, top = top, page = function(sheet, more)
			--: is(sheet, looks.Sheet); is(more, List(things.Thing))
			local above = top(sheet)
			for _, one in ipairs(more) do above[#above + 1] = one end
			return { title = around.thing.name, look = sheet, top = above, main = { kind = "field", key = "text", label = around.thing.name, field = on, letters = is_code and "fixed" or nil, tab = is_code and TAB or nil, hangs = is_code, numbers = is_code } }
		end, is_troubled = function()
			noted:read("trouble")
			return trouble ~= nil or #encoding.top(nil) > 0
		end, bytes = function() return text_files.write(typed(), form) end, file_bytes = function() return text_files.write(given, form) end, now = function(file, mine)
			--: is(file, String); is(mine, String)
			theirs = nil
			local in_it, new_form = text_files.read(file)
			form = new_form
			now_given(in_it, nil)
			local text = text_files.read_as(mine, form)
			wrong(nil)
			if text ~= typed() then on:replace_with(text) end
			noted:wrote("unsaved")
		end, is_settled = function() return theirs == nil and coming == nil end, recoded = recoded, closing = function()
			if applying and applying.close(theirs == nil) then now_given(typed(), on:version()) end
			applying = nil
		end, close = function(tell)
			told_closed = tell
			on:color(nil)
			settled()
		end, unsaved = function()
			noted:read("unsaved")
			noted:read("trouble")
			return is_changed()
		end, out = function(out)
			--: is(out, Map(String, json.Json))
			out.given = text_files.digest(given)
			out.anchor, out.caret = on:selection()
			if is_comparing then out.compares = true end
			local folding = on.folding
			if folding and #folding.folded > 0 then
				local folds = {} --: is(folds, List(json.Json))
				for i, at in ipairs(folding:out()) do folds[i] = at end
				out.folds, out.shown = { is = "list", items = folds }, text_files.digest(typed())
			end
			encoding.out(out)
			local now = coming
			if now then out.coming = text_files.digest(now) end
			return { is = "object", fields = out }
		end, actions = function()
			noted:read("unsaved")
			local text, out, is_unsaved = theirs, {}, is_changed()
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
					theirs = nil
					on:replace_with(text)
					now_given(text, on:version())
					if is_mine then on:replace_with(mine) end
					wrong(nil)
					around.note()
					if is_mine then write(false) end
				end
				add("keep_mine", function() choose(true) end)
				add("take_theirs", function() choose(false) end)
			elseif is_unsaved then
				add("save", function() write(false) end)
				add("discard", function()
					on:replace_with(given)
					around.note()
				end)
			end
			if is_comparing then add("hide_changes", function() compare(false) end)
			elseif is_unsaved then add("show_changes", function() compare(true) end) end
			if not applied then encoding.actions(add) end
			if not text and encoding.is_other() and around.part.can.replace then add("save_as_utf8", function()
				encoding.to_utf8()
				write(false)
			end) end
			for _, one in ipairs(typing.actions(on)) do add(one.id, one.run) end
			if applied and is_unsaved and applied.problem() then
				add("copy_changes", function()
					local offered, gone = applied.copied(given, typed())
					if not offered then return around.say("Can't copy the changes: the text has an error.") end
					around.copy(offered)
					around.say(#gone == 0 and "Copied the changes" or "Copied the changes. Also delete there: " .. table.concat(gone, ", "))
				end)
			end
			if is_unsaved then add("save_copy", function() encoding.add(around.thing.name, text_files.write(typed(), form)) end) end
			return out
		end, history = { text = "typing", can = function(is_forth)
			return on:can_step(is_forth)
		end, step = function(is_forth) on:step(is_forth) end }, looked = function() look_again(nil, false) end, reload = function(done)
			hearers[#hearers + 1] = done
			look_again(nil, false)
		end })
	end) end)
end
--: is_function(open, { way.Around, Coloring, Optional(Join), Function({ Optional(Text) }, {}), Optional(encoded.Encoded) }, {})

M.open, M.MOST_BYTES = open, MOST_BYTES

return M
