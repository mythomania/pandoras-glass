-- The text of a file while it's open, whichever Way shows it: what is typed is in the file once the person says so, and never over what somebody else has written there meanwhile. Until then it's kept with
-- all that can be undone (everything.written).
--
--   open_text.open(around, coloring, join, told): told(text), or told(nil) if it isn't a text, or is too long. coloring: which languages (writing.languages) can be highlighted, and what does that
--     join(base, mine, theirs) -> what both did to base; or nil if it isn't to be done without a person, and what to say then
--   text.field: what is typed (ui.field); begun: what the file had when it was opened; saved: what the Way's out() had besides, by name
--     page(sheet, more) -> the page with `more` above and the text itself, in a fixed-width font if it's code
--     top(sheet) -> what is to be said and asked above it, as things of a page. is_troubled(): whether there is any of it
--     bytes(), file_bytes(): what the file would have if this were saved, and what it has. now(file, mine): these two, as bytes, are what the file has and what is here now, such as after another view changed them.
--       is_settled(): nothing is being written, and nobody else has changed the file
--     out(own) -> own with what this has to have again. closing(), unsaved(), close(told), actions(), history, looked(), reload(told): as those of a View
--   open_text.whole_letters(begins) -> the beginning of a file without a letter that goes on after it. open_text.is_text(bytes)
local changes = require("things.changes")
local colorers = require("writing.colorer")
local fields = require("ui.field")
local hash = require("web.hash")
local invoking = require("actions.invoking")
local json = require("web.json")
local languages = require("writing.languages")
local looks = require("ui.looks")
local pieces = require("text.pieces")
local results = require("results")
local selections = require("window.selections")
local things = require("ui.things")
local typing = require("ui.typing")
local way = require("everything.way")

local M = {}

--: Join = Function({ String, String, String }, { Optional(String), Optional(String) })
--: Coloring = { languages = List(languages.Language), colorer = colorers.Colorer }
--: Text = { field = fields.Field, begun = String, page = Function({ looks.Sheet, List(things.Thing) }, { things.Page }), saved = Map(String, json.Json), top = Function({ looks.Sheet }, { List(things.Thing) }), is_troubled = Function({}, { Boolean }), out = Function({ Map(String, json.Json) }, { json.Json }), bytes = Function({}, { String }), file_bytes = Function({}, { String }), now = Function({ String, String }, {}), is_settled = Function({}, { Boolean }), unsaved = Function({}, { Boolean }), closing = Function({}, {}), close = Function({ Function({}, {}) }, {}), actions = Function({}, { List(invoking.Action) }), history = way.History, looked = Function({}, {}), reload = Function({ Function({ Optional(String) }, {}) }, {}) }

-- More than anybody has written by hand, and than can be broken into lines at each letter that is typed.
local MOST_BYTES = 4 * 2 ^ 20
local MARK = "\239\187\191"
-- Languages for prose, which keep the usual font. TAB: in spaces.
local PROSE = { asciidoc = true, markdown = true, typst = true } --: is(PROSE, Map(String, Boolean))
local TAB = 4

local function is_text(bytes)
	--: is(bytes, String)
	return json.is_utf8(bytes) and not bytes:find("[%z\1-\8\14-\26\28-\31]")
end
-- The last letter may go on after what was read.
local function whole_letters(begins) return #begins < way.BEGINS and begins or (begins:gsub("[\192-\255][\128-\191]*$", "")) end
--: is_function(whole_letters, { String }, { String })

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
	local old = on:text()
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

local function open(around, coloring, join, told)
	--: is(around, way.Around); is(coloring, Coloring)
	--: is(join, Optional(Join)); is(told, Function({ Optional(Text) }, {}))
	local size = around.part.value.size_bytes
	if type(size) == "number" and size > MOST_BYTES then return told(nil) end
	around.begins(function(begins) if begins.is ~= "done" or not is_text(whole_letters(begins.value)) then return told(nil) end around.read(function(read)
		if read.is ~= "done" or not is_text(read.value) then return told(nil) end
		local kept, noted = around.kept, changes.new()
		local saved = around.saved
		local own = type(saved) == "table" and saved.is == "object" and saved.fields or {} --: is(own, Map(String, json.Json))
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
		local applying = nil --: is(applying, Optional(way.Applying))
		local function typed() return field and field:text() or given end
		--: is_function(typed, {}, { String })
		-- given in pieces, which it shares with what is typed as far as possible, so that comparing the two is cheap.
		local in_file, is_comparing = pieces.of(given), false --: is(is_comparing, Boolean)
		local function now_given(text, content)
			--: is(text, String); is(content, Optional(pieces.Pieces))
			given, in_file = text, content or pieces.of(text)
			if is_comparing and field then field:compare(in_file) end
		end
		--: is_function(now_given, { String, Optional(pieces.Pieces) }, {})
		local function is_changed() return field ~= nil and not pieces.is_equal(field.on.content, in_file) end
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
				local ok, why = applying.save(bytes_of(text))
				if not ok then return wrong(why) end
				now_given(text, field and field.on.content)
				wrong(nil)
				around.note()
				around.say("Saved")
				is_said = true
				return
			end
			coming = text
			local content = field and field.on.content
			-- If this ends in the middle, the file is as it was, or as it is said here, and both were this program.
			around.note()
			around.replace(bytes_of(text), function(result)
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
			around.read_again(function(now)
				if coming then
					is_again = true
					return
				end
				local heard = hearers
				hearers = {}
				for _, hear in ipairs(heard) do hear(now.is ~= "done" and "Can't read the file." or nil) end
				if now.is ~= "done" then wrong("Can't read the file: " .. results.why(now))
				elseif not is_text(now.value) then
					theirs = theirs or ""
					wrong("Another program changed this file, and it's no longer text.")
				else
					local before_mark, before_ends = mark, ends
					local text, mine, on = shown_of(now.value), typed(), field
					if text == mine or mine == given then
						-- Nothing is here that isn't in the file.
						theirs = nil
						wrong(nil)
						if on and mine ~= text then replace_with(on, text) end
						now_given(text, on and on.on.content)
					elseif text ~= given then
						local both, said = nil, nil --: is(both, Optional(String)); is(said, Optional(String))
						if join then both, said = join(given, mine, text) end
						if both and on then
							theirs = nil
							now_given(text, nil)
							wrong(nil)
							replace_with(on, both)
							around.say("Merged with changes made by another program")
						else
							mark, ends = before_mark, before_ends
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
		local on = kept:field("text", { text = given, multiline = true, now_ms = around.now_ms, changed = function()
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
			return type(said) == "string" and (said == text or said == digest(text))
		end
		--: is_function(was, { Optional(json.Json), String }, { Boolean })
		if on:text() ~= given and not was(own.given, given) and not was(own.coming, given) then
			if was(own.given, on:text()) then replace_with(on, given) else conflict(given, nil) end
		end
		local language, outer = languages.of(coloring.languages, around.thing.name, on:text())
		if language then on:color(coloring.colorer.open(language.name, function() return on:text() end, outer and outer.name)) end
		local is_code = language ~= nil and not PROSE[language.name]
		if language and is_code then
			local code = { line = language.line, around = language.around, indent = nil } --: is(code, fields.Code)
			on:write_as(code)
		end
		local anchor, caret = own.anchor, own.caret
		local function is_place(at)
			--: is(at, Number)
			return at >= 0 and at <= #on:text() and at % 1 == 0 and not is_middle(on:text(), at)
		end
		if type(anchor) == "number" and type(caret) == "number" and is_place(anchor) and is_place(caret) then on.on:select(anchor, caret)
		elseif own.given == nil then on.on:select(0, 0) end
		-- What differs from the file, shown in the text itself.
		local function compare(so)
			--: is(so, Boolean)
			is_comparing = so
			on:compare(so and in_file or nil)
			local comparison = on.comparison
			-- What has the caret is never folded.
			local first = comparison and comparison.regions[1]
			if first then
				on.on:select(first.from_after, first.from_after)
				on:touched()
			end
			noted:wrote("unsaved")
		end
		--: is_function(compare, { Boolean }, {})
		if own.compares == true and is_changed() then
			is_comparing = true
			on:compare(in_file)
		end
		local applied = around.applied
		if applied then
			local now = applied.open({ text = typed, set = function(text) replace_with(on, text) end })
			applying = now
			local held = now.held
			if held and on:text() == given then replace_with(on, held) end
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
		told({ field = on, begun = given, saved = own, top = top, page = function(sheet, more)
			--: is(sheet, looks.Sheet); is(more, List(things.Thing))
			local above = top(sheet)
			for _, one in ipairs(more) do above[#above + 1] = one end
			return { title = around.thing.name, look = sheet, top = above, main = { kind = "field", key = "text", label = around.thing.name, field = on, letters = is_code and "fixed" or nil, tab = is_code and TAB or nil, hangs = is_code, numbers = is_code } }
		end, is_troubled = function()
			noted:read("trouble")
			return trouble ~= nil
		end, bytes = function() return bytes_of(typed()) end, file_bytes = function() return bytes_of(given) end, now = function(file, mine)
			--: is(file, String); is(mine, String)
			theirs = nil
			now_given(shown_of(file), nil)
			local text = mine:sub(1, #MARK) == MARK and mine:sub(#MARK + 1) or mine
			if ends == "\r\n" then text = text:gsub("\r\n", "\n") end
			wrong(nil)
			if text ~= typed() then replace_with(on, text) end
			noted:wrote("unsaved")
		end, is_settled = function() return theirs == nil and coming == nil end, closing = function()
			if applying and applying.close(theirs == nil) then now_given(typed(), on.on.content) end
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
			out.given, out.anchor, out.caret = digest(given), on.on.anchor, on.on.caret
			if is_comparing then out.compares = true end
			local now = coming
			if now then out.coming = digest(now) end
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
					on.on:set_text(text)
					now_given(text, on.on.content)
					if is_mine then on.on:set_text(mine) end
					on:touched()
					wrong(nil)
					around.note()
					if is_mine then write(false) end
				end
				add("keep_mine", function() choose(true) end)
				add("take_theirs", function() choose(false) end)
			elseif is_unsaved then
				add("save", function() write(false) end)
				add("discard", function()
					replace_with(on, given)
					around.note()
				end)
			end
			if is_comparing then add("hide_changes", function() compare(false) end)
			elseif is_unsaved then add("show_changes", function() compare(true) end) end
			for _, one in ipairs(typing.actions(on)) do add(one.id, one.run) end
			if applied and is_unsaved and applied.problem() then
				add("copy_changes", function()
					local lines, gone = applied.copied(given, typed())
					if not lines then return around.say("Can't copy the changes: the text has an error.") end
					around.copy(selections.text(lines))
					around.say(#gone == 0 and "Copied the changes" or "Copied the changes. Also delete there: " .. table.concat(gone, ", "))
				end)
			end
			if is_unsaved then add("save_copy", function() around.add(around.thing.name, bytes_of(typed())) end) end
			return out
		end, history = { text = "typing", can = function(is_forth)
			on:shown()
			return #(is_forth and on.on.undone or on.on.done) > 0
		end, step = function(is_forth)
			if is_forth then on.on:redo() else on.on:undo() end
			on:touched()
		end }, looked = function() look_again(nil, false) end, reload = function(done)
			hearers[#hearers + 1] = done
			look_again(nil, false)
		end })
	end) end)
end
--: is_function(open, { way.Around, Coloring, Optional(Join), Function({ Optional(Text) }, {}) }, {})

M.is_text, M.whole_letters, M.open, M.MOST_BYTES = is_text, whole_letters, open, MOST_BYTES

return M
