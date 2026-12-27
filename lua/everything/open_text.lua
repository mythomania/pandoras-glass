-- The text of a file while it's open, whichever Way shows it: what is typed is in the file once the person says so, and never over what somebody else has written there meanwhile. Until then it's kept with
-- all that can be undone (everything.written).
--
--   open_text.open(around, coloring, join, told, encoding): told(text), or told(nil) if it isn't a text, or is too long. coloring: which languages (writing.languages) can be highlighted, and what does that;
--     since: what the lines are compared with that are marked as changed (Since); nil: none are
--     language: the person's, by which an encoding is guessed. encoding: an everything.encoded that others use, too; nil: one of its own
--     join(base, mine, theirs) -> what both did to base; or nil if it isn't to be done without a person, and what to say then
--   text.field: what is typed (ui.field); saved: what the Way's out() had besides, by name
--     page(sheet, more) -> the page with `more` above and the text itself, in a fixed-width font if it's code
--     top(sheet) -> what is to be said and asked above it, as things of a page. is_troubled(): whether there is any of it
--     bytes(), file_bytes(): what the file would have if this were saved, and what it has. now(file, mine): these two, as bytes, are what the file has and what is here now, such as after another view changed them.
--       Both are in UTF-8, whatever is in the file. recoded(): the encoding is another one now
--       is_settled(): nothing is being written, and nobody else has changed the file
--     out(own) -> own with what this has to have again. closing(), unsaved(), close(told), actions(), history, looked(), reload(told): as those of a View
local changes = require("things.changes")
local colorers = require("writing.colorer")
local earlier = require("files.earlier")
local elements = require("ui.elements")
local encoded = require("everything.encoded")
local fields = require("ui.field")
local invoking = require("actions.invoking")
local json = require("web.json")
local languages = require("writing.languages")
local looks = require("ui.looks")
local results = require("results")
local pieces = require("text.pieces")
local long = require("text.long")
local outlines = require("writing.outlines")
local text_files = require("everything.text_files")
local things = require("ui.things")
local typing = require("ui.typing")
local way = require("everything.way")

local M = {}

-- As fields.version gives it. Only ui.field knows what is in it: in a page it's another one.
--: local Version = pieces.Pieces
--: Join = Function({ String, String, String }, { Optional(String), Optional(String) })
-- outliner: another one, with writing.outlines' languages, which outlined() gives.
-- of(at): of the file at this address, as files.earlier has it. later(f): runs f soon.
--: Since = { of = Function({ String, earlier.Told }, { Optional(Function({}, {})) }), later = Function({ Function({}, {}) }, {}) }
--: Coloring = { since = Optional(Since), outliner = Optional(colorers.Colorer), outlined = Optional(Function({}, { List(languages.Language) })), languages = List(languages.Language), colorer = colorers.Colorer, language = Optional(String) }
--: Text = { field = fields.Field, page = Function({ looks.Sheet, List(things.Thing) }, { things.Page }), saved = Map(String, json.Json), top = Function({ looks.Sheet }, { List(things.Thing) }), is_troubled = Function({}, { Boolean }), out = Function({ Map(String, json.Json) }, { json.Json }), bytes = Function({}, { String }), file_bytes = Function({}, { String }), now = Function({ String, String }, {}), is_settled = Function({}, { Boolean }), recoded = Function({}, {}), unsaved = Function({}, { Boolean }), closing = Function({}, {}), close = Function({ Function({}, {}) }, {}), actions = Function({}, { List(invoking.Action) }), history = way.History, looked = Function({}, {}), reload = Function({ Function({ Optional(String) }, {}) }, {}) }

-- It's in memory once, with an index of about 13 %, and a second and third time only for a moment, such as while it's read, saved or compared. It isn't mapped: if another program
-- shortened the file, reading the missing part would end this program, and if it changed the file, what is typed would belong to another text.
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
		local encoding = given_encoding or encoded.new({ around = around, language = coloring.language, saved = own }) encoding.read(false, function(_, read)
		if not read then return told(nil) end
		local kept, noted = around.kept, changes.new()
		-- given: what is in the file, as far as is known here. coming: what is being written into it. theirs: what somebody else has put there while something was typed here. Until the
		-- person says which of the two stays, nothing is written. trouble: why what was to be saved isn't in the file.
		-- All three as versions, which share the text with what is typed as far as possible: comparing them is cheap, and a long text is in memory only once.
		local given, form = read.content, read.form
		local coming, theirs, trouble = nil, nil, nil
		--: is(coming, Optional(Version)); is(theirs, Optional(Version)); is(trouble, Optional(String))
		-- is_said: that it's saved is still to be read.
		-- starts_over: it reads otherwise now, so nothing that was done to it can be undone.
		-- is_unwritable: trouble is about a character that this encoding doesn't have.
		local is_again, is_said, is_unwritable, starts_over, told_closed = false, false, false, false, nil
		-- Which version of the file `given` is.
		local version = around.version and around.version() --: is(version, Optional(String))
		--: is(is_again, Boolean); is(is_said, Boolean); is(is_unwritable, Boolean); is(starts_over, Boolean); is(told_closed, Optional(Function({}, {})))
		local field = nil --: is(field, Optional(fields.Field))
		local applying = nil --: is(applying, Optional(way.Applying))
		local function typed() return field and field:version() or given end
		--: is_function(typed, {}, { Version })
		-- since_commit: with that instead of the file.
		local is_comparing, since_commit = false, false --: is(is_comparing, Boolean); is(since_commit, Boolean)
		-- What the file had in the last commit, and followed_at: at which address that is followed; "": not.
		local since, committed, commit_bytes, followed_at, unfollow, is_closed = coloring.since, nil, nil, "", nil, false
		--: is(since, Optional(Since)); is(committed, Optional(Version)); is(commit_bytes, Optional(String)); is(unfollow, Optional(Function({}, {}))); is(is_closed, Boolean)
		-- The colors of an earlier version of the text; nil: it has none.
		local colors_of = nil --: is(colors_of, Optional(Function({ Version }, { Optional(colorers.Colored) })))
		local function show_difference()
			local on = field
			if not on then return end
			-- Until the person has decided, theirs is what the file has.
			local content = since_commit and committed or theirs or given
			on:compare(content, nil, colors_of and colors_of(content) or nil)
		end
		local function now_given(content)
			--: is(content, Version)
			given = content
			if field then field:know(content) end
			if is_comparing and not since_commit then show_difference() end
		end
		--: is_function(now_given, { Version }, {})
		-- Marks what has changed since the last commit, or nothing.
		local function mark()
			local now, on, bytes = since, field, commit_bytes
			if not now or not on then return end
			local text = bytes and encoding.earlier(bytes)
			local content = text and fields.sharing(fields.version(text_files.read_as(text, form)), given) or nil
			committed = content
			on:mark_changes(content, now.later)
			if since_commit then
				if content then show_difference() else
					is_comparing, since_commit = false, false
					on:compare(nil)
				end
			end
			noted:wrote("unsaved")
		end
		local function follow_commit(at)
			--: is(at, String)
			local now = since
			if not now or at == followed_at then return end
			local is_begun = followed_at ~= ""
			followed_at = at
			-- Not while the page is described that asks for it.
			now.later(function()
				if at ~= followed_at or is_closed then return end
				local stop = unfollow
				if stop then stop() end
				unfollow = nil
				if is_begun and commit_bytes then
					commit_bytes = nil
					mark()
				end
				if at == "" then return end
				unfollow = now.of(at, function(bytes)
					if is_closed or at ~= followed_at then return end
					commit_bytes = bytes
					mark()
				end)
			end)
		end
		--: is_function(follow_commit, { String }, {})
		local function is_changed() return field ~= nil and not field:is_at(given) end
		--: is_function(is_changed, {}, { Boolean })
		local function wrong(why)
			--: is(why, Optional(String))
			trouble, is_unwritable = why, false
			noted:wrote("trouble")
		end
		-- Whoever closed it hears once nothing more is going to be written.
		local function settled()
			local tell = told_closed
			if not tell or coming then return end
			told_closed = nil
			tell()
		end
		local function conflict(content, said)
			--: is(content, Version); is(said, Optional(String))
			theirs = content
			wrong(said or "Another program changed this file. Your changes aren't saved.")
			if is_comparing and not since_commit then show_difference() end
		end
		--: is_function(conflict, { Version, Optional(String) }, {})
		local look_again
		-- The earlier version may read otherwise, too.
		local is_recoded = false
		local hearers = {} --: is(hearers, List(Function({ Optional(String) }, {})))
		-- is_once_more: it failed before.
		local function write(is_once_more)
			--: is(is_once_more, Boolean)
			local content = typed()
			if coming then return end
			if applying then
				coming = content
				return applying.save(text_files.write(fields.text_of(content), form), function(ok, why)
					coming = nil
					if ok then
						now_given(content)
						wrong(nil)
						around.note()
						if not told_closed then around.say("Saved") end
						is_said = true
					else wrong(why) end
					if is_again then
						is_again = false
						look_again(nil, false)
					end
					settled()
				end)
			end
			coming, version = content, nil
			-- If this ends in the middle, the file is as it was, or as it is said here, and both were this program.
			around.note()
			encoding.replace(content, form, function(result, lacks_some)
				coming = nil
				-- Whatever the file is by now, this content can't be written.
				if result.is ~= "done" and lacks_some then
					wrong("Not saved: " .. results.why(result))
					is_unwritable = true
					if is_again then
						is_again = false
						look_again(nil, false)
					end
					return settled()
				end
				-- Perhaps because it isn't any more what it was: then it depends on what is in it now.
				if result.is ~= "done" then return look_again(results.why(result), is_once_more) end
				now_given(content)
				version = around.version and around.version()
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
		-- is_read: it's another version by now.
		look_again = function(why, is_once_more, is_read)
			--: is(why, Optional(String)); is(is_once_more, Boolean); is(is_read, Optional(Boolean))
			if coming then
				is_again = true
				return
			end
			local before, is_still = version, around.is_still
			-- Most often it's this program that has changed it, or another file beside it was changed.
			if before and is_still and not why and not theirs and not trouble and not starts_over and not is_read then
				return is_still(before, function(so)
					if not so then return look_again(why, is_once_more, true) end
					local heard = hearers
					hearers = {}
					for _, hear in ipairs(heard) do hear(nil) end
					settled()
				end)
			end
			encoding.read(true, function(result, now)
				if coming then
					is_again = true
					return
				end
				local heard = hearers
				hearers = {}
				for _, hear in ipairs(heard) do hear(result.is ~= "done" and "Can't read the file." or nil) end
				if result.is ~= "done" then wrong("Can't read the file: " .. results.why(result))
				elseif not now then
					theirs = theirs or fields.version("")
					wrong("Another program changed this file, and it's no longer text.")
				else
					version = around.version and around.version()
					local mine, on, content, new_form = typed(), field, now.content, now.form
					if fields.is_same(content, mine) or fields.is_same(mine, given) then
						-- Nothing is here that isn't in the file.
						form, theirs = new_form, nil
						wrong(nil)
						if on and starts_over then
							on.on:start_over(fields.text_of(content))
							on:touched()
						elseif on then on:become(content) end
						starts_over = false
						now_given(on and on:version() or content)
						if is_recoded then
							is_recoded = false
							mark()
						end
					elseif not fields.is_same(content, given) then
						local both, said = nil, nil --: is(both, Optional(String)); is(said, Optional(String))
						if join then both, said = join(fields.text_of(given), fields.text_of(mine), fields.text_of(content)) end
						if both and on then
							form, theirs = new_form, nil
							now_given(content)
							wrong(nil)
							on:replace_with(both)
							around.say("Merged with changes made by another program")
						else
							conflict(fields.sharing(content, given), said)
						end
					elseif why then
						-- What it had is there under another address, such as after it was moved.
						if not is_once_more then return write(true) end
						wrong("Not saved: " .. why)
					else
						theirs = nil
						wrong(nil)
						if is_comparing and not since_commit then show_difference() end
					end
				end
				settled()
			end)
		end
		--: is_function(look_again, { Optional(String), Boolean, Optional(Boolean) }, {})
		local on = kept:field("text", { content = given, multiline = true, can_change = around.part.can.replace == true, now_ms = around.now_ms, changed = function()
			noted:wrote("unsaved")
			if applying then applying.changed() end
			if is_unwritable and not is_changed() then wrong(nil) end
			if is_said then
				is_said = false
				around.say("")
			end
		end })
		field = on
		on.on.stuck = function(is_forth) around.say((is_forth and "Can't redo: typing. The file with the text" or "Can't undo: typing. The file with the removed text") .. " can't be read.") end
		-- What was read from the journal is another string.
		on:share(given)
		-- Whether that was what the file had when it was here the last time.
		local function was(said, content)
			--: is(said, Optional(json.Json)); is(content, Version)
			return type(said) == "string" and text_files.is_of(said, content)
		end
		--: is_function(was, { Optional(json.Json), Version }, { Boolean })
		if is_changed() and not was(own.given, given) and not was(own.coming, given) then
			if was(own.given, typed()) then on:become(given) else conflict(given, nil) end
		end
		local language, outer = languages.of(coloring.languages, around.thing.name, begins.value)
		if language then
			local name, around_it = language.name, outer and outer.name
			on:color(coloring.colorer.open(name, function(most) return fields.text_within(on:version(), most) end, around_it))
			colors_of = function(content)
				--: is(content, Version)
				return coloring.colorer.open(name, function(most) return fields.text_within(content, most) end, around_it)
			end
		end
		local is_code = language ~= nil and not PROSE[language.name]
		if language and is_code then
			local code = { line = language.line, around = language.around, indent = nil, blocks = language.blocks } --: is(code, fields.Code)
			on:write_as(code)
		end
		local outliner, outlined, name_here = coloring.outliner, coloring.outlined, language and language.name
		if outliner and outlined and name_here and languages.called(outlined(), name_here) then
			local reader = outliner --: is(reader, colorers.Colorer)
			on:outlines_by(function(told) return outlines.read(reader, name_here, on:text(), on:size(), told) end)
		end
		local folding, folds = on.folding, own.folds
		-- Only where the text is what it was then.
		if folding and type(folds) == "table" and folds.is == "list" and own.shown == text_files.digest_of(typed()) then
			local these = {} --: is(these, List(Number))
			for _, at in ipairs(folds.items) do if type(at) == "number" then these[#these + 1] = at end end
			folding:back(these)
		else end
		local anchor, caret = own.anchor, own.caret
		if not (type(anchor) == "number" and type(caret) == "number" and on:select(anchor, caret)) and own.given == nil then on:select(0, 0) end
		local top, over = own.top, own.top_over
		if type(top) == "number" and type(over) == "number" and top > 0 then
			local begins = { at = top, over = over } --: is(begins, long.Top)
			on.begins = begins
		end
		-- What differs from the file, shown in the text itself.
		local function compare(so, is_since)
			--: is(so, Boolean); is(is_since, Boolean)
			is_comparing, since_commit = so, is_since
			if so then show_difference() else on:compare(nil) end
			-- What has the caret is never folded.
			if so then on:go_to_change() end
			noted:wrote("unsaved")
		end
		--: is_function(compare, { Boolean, Boolean }, {})
		if own.compares == true and is_changed() then
			is_comparing = true
			show_difference()
		end
		local function recoded()
			starts_over, is_recoded = true, true
			look_again(nil, false)
		end
		if not given_encoding then encoding.on(recoded, is_changed) end
		local applied = around.applied
		if applied then
			local now = applied.open({ text = function() return on:text() end, set = function(text) on:replace_with(text) end })
			applying = now
			local held = now.held
			if held and not is_changed() then on:replace_with(held) end
			now.changed()
		end
		local shows = nil --: is(shows, Optional(elements.Shows))
		local function top(sheet)
			--: is(sheet, looks.Sheet)
			noted:read("trouble")
			local out, now = encoding.top(sheet.trouble), trouble --: is(out, List(things.Thing))
			local why = applied and applied.problem()
			if why then out[#out + 1] = { kind = "text", key = "problem", look = sheet.trouble, text = why } end
			if now then out[#out + 1] = { kind = "text", key = "trouble", look = sheet.trouble, text = now, live = "alert" } end
			local choices = {} --: is(choices, List(String))
			if theirs then
				noted:read("unsaved")
				choices[1], choices[2], choices[3] = "keep_mine", "take_theirs", is_comparing and "hide_changes" or "show_changes"
			end
			if now and encoding.is_other() and is_changed() then choices[#choices + 1] = "save_as_utf8" end
			if #choices > 0 then
				local buttons = {} --: is(buttons, List(things.Thing))
				for i, id in ipairs(choices) do buttons[i] = { kind = "button", key = id, look = sheet.choice, text = around.label(id), press = function() around.run(id, { around.thing }) end } end
				out[#out + 1] = { kind = "group", key = "choices", look = sheet.both, children = buttons }
			end
			return out
		end
		--: is_function(top, { looks.Sheet }, { List(things.Thing) })
		told({ field = on, saved = own, top = top, page = function(sheet, more)
			--: is(sheet, looks.Sheet); is(more, List(things.Thing))
			local above, set = top(sheet), around.seen("text", around.thing).editor
			for _, one in ipairs(more) do above[#above + 1] = one end
			local numbers, guides = set.line_numbers, set.indent_guides
			if numbers == nil then numbers = is_code end
			if guides == nil then guides = is_code end
			follow_commit(set.changed_lines ~= false and not around.is_derived and around.at() or "")
			-- The same table as long as nothing in it changes: elements.Shows is compared by identity.
			local now = { wraps = set.wrap ~= false, guides = guides, spaces = set.whitespace == true, same = set.same_word ~= false, place = set.position ~= false and (set.position or is_code), place_stays = set.position_always == true } --: is(now, elements.Shows)
			local old = shows
			if not old or old.wraps ~= now.wraps or old.guides ~= now.guides or old.spaces ~= now.spaces or old.same ~= now.same or old.place ~= now.place or old.place_stays ~= now.place_stays then shows = now end
			return { title = around.thing.name, look = sheet, top = above, main = { kind = "field", key = "text", label = around.thing.name, field = on, letters = is_code and "fixed" or nil, tab = is_code and TAB or nil, hangs = is_code, numbers = numbers, shows = shows } }
		end, is_troubled = function()
			noted:read("trouble")
			return trouble ~= nil or #encoding.top(nil) > 0
		end, bytes = function() return text_files.write(on:text(), form) end, file_bytes = function() return text_files.write(fields.text_of(given), form) end, now = function(file, mine)
			--: is(file, String); is(mine, String)
			theirs = nil
			local in_it, new_form = text_files.read(file)
			form = new_form
			now_given(fields.version(in_it))
			local text = text_files.read_as(mine, form)
			wrong(nil)
			on:replace_with(text)
			on:share(given)
			noted:wrote("unsaved")
		end, is_settled = function() return theirs == nil and coming == nil end, recoded = recoded, closing = function()
			if applying and applying.close(theirs == nil) then now_given(on:version()) end
			applying = nil
		end, close = function(tell)
			told_closed, is_closed = tell, true
			on:color(nil)
			local stop, now = unfollow, since
			unfollow = nil
			if stop then stop() end
			if now then on:mark_changes(nil, now.later) end
			settled()
		end, unsaved = function()
			noted:read("unsaved")
			noted:read("trouble")
			return is_changed()
		end, out = function(out)
			--: is(out, Map(String, json.Json))
			out.given = text_files.digest_of(given)
			out.anchor, out.caret = on:selection()
			local top = on:top()
			if top then out.top, out.top_over = top.at, top.over end
			if is_comparing and not since_commit then out.compares = true end
			local folding = on.folding
			if folding and #folding.folded > 0 then
				local folds = {} --: is(folds, List(json.Json))
				for i, at in ipairs(folding:out()) do folds[i] = at end
				out.folds, out.shown = { is = "list", items = folds }, text_files.digest_of(typed())
			end
			encoding.out(out)
			local now = coming
			if now then out.coming = text_files.digest_of(now) end
			return { is = "object", fields = out }
		end, actions = function()
			noted:read("unsaved")
			local other, out, is_unsaved = theirs, {}, is_changed()
			--: is(out, List(invoking.Action))
			local function add(id, run)
				--: is(id, String); is(run, Function({}, {}))
				out[#out + 1] = { id = id, needs = {}, run = function(_, context)
					run()
					context.finish()
				end }
			end
			if other then
				-- What isn't chosen is one step back.
				local function choose(is_mine)
					--: is(is_mine, Boolean)
					local mine = on:version()
					theirs = nil
					on:become(other)
					now_given(on:version())
					if is_mine then on:become(mine) end
					wrong(nil)
					around.note()
					if is_mine then write(false) end
				end
				add("save", function() around.say("Not saved. Choose a version first.") end)
				add("keep_mine", function() choose(true) end)
				add("take_theirs", function() choose(false) end)
			elseif is_unsaved then
				add("save", function() write(false) end)
				add("discard", function()
					on:become(given)
					around.note()
				end)
			end
			if is_comparing then add("hide_changes", function() compare(false, false) end)
			else
				if is_unsaved then add("show_changes", function() compare(true, false) end) end
				local marks = on.marks
				if committed and marks and #marks.regions > 0 then add("show_changes_since_commit", function() compare(true, true) end) end
			end
			if not applied and not around.is_derived then encoding.actions(add) end
			if not other and encoding.is_other() and around.part.can.replace then add("save_as_utf8", function()
				encoding.to_utf8()
				write(false)
			end) end
			for _, one in ipairs(typing.actions(on)) do add(one.id, one.run) end
			if applied and is_unsaved and applied.problem() then
				add("copy_changes", function()
					local offered, gone = applied.copied(fields.text_of(given), on:text())
					if not offered then return around.say("Can't copy the changes: the text has an error.") end
					around.copy(offered)
					around.say(#gone == 0 and "Copied the changes" or "Copied the changes. Also delete there: " .. table.concat(gone, ", "))
				end)
			end
			if is_unsaved then add("save_copy", function() encoding.add(around.thing.name, text_files.write(on:text(), form)) end) end
			return out
		end, history = { text = "typing", can = function(is_forth)
			return on:can_step(is_forth)
		end, step = function(is_forth) return on:step(is_forth) end }, looked = function() look_again(nil, false) end, reload = function(done)
			hearers[#hearers + 1] = done
			look_again(nil, false)
		end })
	end) end)
end
--: is_function(open, { way.Around, Coloring, Optional(Join), Function({ Optional(Text) }, {}), Optional(encoded.Encoded) }, {})

M.open, M.MOST_BYTES = open, MOST_BYTES

return M
