-- Finding and replacing in the files of a folder, shown in the folder's window in place of its items. The search is pdog.file_search; its matches are proposed edits (ui.edit_review), which are only made
-- when the person says so, as unsaved changes (pdog.file_texts). Without a replacement it only shows the matches; deleting them has to be asked for first.
--
--   finding_in_files({ search, coloring }) -> begin(around, files, saved, close) -> a Searching (pdog.viewer). files: around.files. saved: an earlier out(), or nil. close(): shows the items again
local changes = require("object_store.change_tracking")
local edit_reviews = require("ui.edit_review")
local edit_set = require("text.edit_set")
local fields = require("ui.text_field")
local file_search = require("pdog.file_search")
local invoking = require("actions.action")
local json = require("web.json")
local keeping = require("ui.persistent_state")
local languages = require("writing.languages")
local looks = require("ui.style_sheets")
local matching = require("text.find_and_replace")
local open_text = require("pdog.open_text")
local pattern = require("text.regular_expression")
local results = require("results")
local texts_at = require("pdog.file_texts")
local things = require("ui.page_description")
local timers = require("ui.timer")
local values = require("web.json_validation")
local way = require("pdog.viewer")

--: local Json = json.Json
--: Options = { search = file_search.Search, coloring = open_text.Coloring }
--: is_data_type(Options)
-- What an entry replaces, as its replacement changes with what is typed.
--: Matched = { match = pattern.Match, content = String }
-- code: nil if it's no code.
--: Language = { name = String, outer = Optional(String), code = Optional(fields.CodeOptions) }

-- WAITS_MS: after typing, until it's searched. SHOWS_MS: how often more matches are shown. SAID: how much of what was replaced is repeated
local WAITS_MS, SHOWS_MS, SAID = 200, 100, 30
-- With this many bytes to read for each search, an index is offered. INDEX_SIZE: how much larger it is than the texts, measured with our own code
local WORTH_INDEXING, INDEX_SIZE = 2e7, 1.5
-- What a person rarely means, unless they say so: the files of Git itself.
local EXCLUDED = ".git"
local PROSE = { asciidoc = true, markdown = true, typst = true } --: is(PROSE, Set(String))
local TYPED, CHECKS = { "find", "replace", "include", "exclude" }, { "case", "word", "pattern", "hidden", "ignored" } --: is(TYPED, List(String)); is(CHECKS, List(String))
local LABELS = { find = "Find", replace = "Replace with", include = "Files to include", exclude = "Files to exclude", case = "Match case", word = "Whole words", pattern = "Regular expression", hidden = "Hidden files", ignored = "Files ignored by Git" }
--: is(LABELS, Map(String, String))
local SKIPPED = { { "hidden", "hidden" }, { "ignored", "ignored by Git" }, { "excluded", "excluded" }, { "binary", "not text" }, { "encoded", "not in UTF-8" }, { "large", "too large" }, { "unreadable", "not readable" } } --: is(SKIPPED, List(List(String)))

local function short(text)
	--: is(text, String)
	--: returns(String)
	if #text <= SAID then return text end
	return text:sub(1, SAID):gsub("[\192-\255][\128-\191]*$", "") .. "…"
end
local function counted(count, one, many)
	--: is(count, Number); is(one, String); is(many, String)
	--: returns(String)
	return count == 1 and "1 " .. one or count .. " " .. many
end

return function(o)
	--: is(o, Options)
	return function(around, of_folder, saved, close)
		--: is(around, way.ViewerContext); is(of_folder, way.Files); is(saved, Optional(Json)); is(close, Function({}, {}))
		local texts, path = of_folder.texts, of_folder.path
		local worked, was = pcall(function() return saved and values.expect_fields(saved) or {} end)
		local noted, before = changes.create_change_log(), worked and was or {}
		--: is(before, Map(String, Json))
		local timer, shows, running = nil, nil, nil --: is(timer, Optional(timers.Timer)); is(shows, Optional(timers.Timer)); is(running, Optional(results.Operation))
		local is_on, checks, typed = true, {}, {} --: is(checks, Map(String, Boolean)); is(typed, Map(String, fields.Field))
		for _, id in ipairs(CHECKS) do checks[id] = before[id] == true end
		-- review: what is shown, perhaps of the search before. names: how its texts are called. matched: by entry. searched: what found them.
		-- in_list: the texts of review.
		local review, names, matched, spoken, in_list, searched = nil, {}, {}, {}, {}, nil
		--: is(in_list, List(edit_set.EditedText)); is(review, Optional(edit_reviews.EditReview)); is(names, Map(String, String)); is(matched, List(Matched)); is(spoken, Map(Number, Language)); is(searched, Optional(matching.TextMatcher))
		local wrong, skipped, is_searching, has_more, is_applying = nil, nil, false, false, false --: is(wrong, Optional(String)); is(skipped, Optional(file_search.Skipped))

		-- checking: the index looks for newer changes. last: what was searched for last.
		local indexing, checking, search_again, last = of_folder.indexing, false, nil, nil --: is(checking, Boolean); is(search_again, Optional(Function({}, {}))); is(last, Optional(matching.TextMatcher))
		-- Whether the matches are to be deleted: until something else is searched for or typed as the replacement.
		local deletes = false --: is(deletes, Boolean)

		local function typed_in(id)
			--: is(id, String)
			--: returns(String)
			local field = typed[id]
			return field and field:get_text() or ""
		end
		local function replaces()
			--: returns(Boolean)
			return deletes or typed_in("replace") ~= ""
		end
		local function end_review()
			local now = review
			review, names, matched, spoken, in_list = nil, {}, {}, {}, {}
			if now then now:close() end
		end
		local function stop()
			local now, waiting, showing = running, timer, shows
			running, timer, shows, is_searching = nil, nil, nil, false
			if now then now.cancel() end
			if waiting then around.timers:cancel_timer(waiting) end
			if showing then around.timers:cancel_timer(showing) end
		end

		-- What was found ---------------------------------------------------------------------------------------------

		local function language_of(index)
			--: is(index, Number)
			--: returns(Optional(Language))
			local known, text = spoken[index], in_list[index]
			if known or not text then return known end
			local language, outer = languages.find_language_by_file(o.coloring.languages, text.address:match("[^/]*$") or "", text.content)
			local new = { name = language and language.name or "", outer = outer and outer.name, code = nil } --: is(new, Language)
			if language and not PROSE[language.name] then new.code = { line_comment_marker = language.line_comment_marker, block_comment_markers = language.block_comment_markers, default_indentation = nil } end
			spoken[index] = new
			return new
		end
		-- What the entry becomes. Without a replacement the list shows the line as it is, as somebody may only be searching.
		local function put_replacement(entry, own, with, by)
			--: is(entry, edit_set.EditEntry); is(own, Matched); is(with, matching.TextMatcher); is(by, String)
			--: returns()
			local part = entry.edit_parts[1]
			if not part then return end
			part.replacement = with.replace_match(own.content, own.match, by)
			entry.label = by == "" and edit_reviews.format_changed_line(own.content, own.match.start_byte, own.match.end_byte, own.content:sub(own.match.start_byte + 1, own.match.end_byte)) or nil
		end
		local function open_match(index)
			--: is(index, Number)
			--: returns()
			local own, one = review, matched[index]
			local entry = own and own.edit_set.entries[index]
			local part = entry and entry.edit_parts[1]
			local text = own and part and own.edit_set.texts[part.text]
			if not one or not text then return end
			of_folder.open(text.address, { from_byte = one.match.start_byte, to_byte = one.match.end_byte, text = one.content:sub(one.match.start_byte + 1, one.match.end_byte) })
		end
		local function show(found, with)
			--: is(found, List(file_search.Found)); is(with, matching.TextMatcher)
			--: returns()
			local new_texts, entries, new_matched, by = {}, {}, {}, typed_in("replace")
			--: is(new_texts, List(edit_set.EditedText)); is(entries, List(edit_set.EditEntry)); is(new_matched, List(Matched))
			if searched ~= with then
				end_review()
				searched = with
			end
			local first = review and #review.edit_set.texts or 0
			for i, one in ipairs(found) do
				names[one.path] = one.name
				new_texts[i] = { address = one.path, content = one.content }
				for _, match in ipairs(one.matches) do
					local entry = { label = nil, edit_parts = { { text = first + i, from_byte = match.start_byte, to_byte = match.end_byte, replacement = "" } } } --: is(entry, edit_set.EditEntry)
					local own = { match = match, content = one.content } --: is(own, Matched)
					put_replacement(entry, own, with, by)
					entries[#entries + 1], new_matched[#new_matched + 1] = entry, own
				end
			end
			for _, one in ipairs(new_matched) do matched[#matched + 1] = one end
			local now = review
			if now then now:add_entries(new_texts, entries)
			elseif #entries > 0 then
				in_list = new_texts
				review = edit_reviews.new({ edit_set = { title = "Matches", texts = new_texts, entries = entries, validate_content = nil }, is_proposal = replaces(), open_entry = open_match, now_ms = around.now_ms, ui_state = around.kept, get_text_name = function(address) return names[address] or address end, create_highlighting_session = function(index, read)
					local language = language_of(index)
					if not language or language.name == "" then return nil end
					return o.coloring.colorer.open_session(language.name, read, language.outer)
				end, get_code_options = function(index)
					local language = language_of(index)
					return language and language.code
				end })
			end
			noted:record_change("page")
		end

		-- is_again: after the index has looked for changes, which needs no other look
		local function search(is_again)
			--: is(is_again, Optional(Boolean))
			--: returns()
			stop()
			deletes = false
			wrong, skipped, has_more = nil, nil, false
			local text = typed_in("find")
			local with, why = matching.create_matcher({ text = text, is_case_sensitive = checks.case == true, is_whole_word = checks.word == true, is_regular_expression = checks.pattern == true })
			if not with then
				end_review()
				wrong = text ~= "" and why or nil
				noted:record_change("page")
				return
			end
			local waiting = {} --: is(waiting, List(file_search.Found))
			local function show_waiting()
				local all = waiting
				waiting, shows = {}, nil
				if #all > 0 then show(all, with) end
			end
			is_searching, last = true, with
			noted:record_change("page")
			running = o.search(path, { matching = with, include = typed_in("include"), exclude = typed_in("exclude"), has_hidden = checks.hidden == true, has_ignored = checks.ignored == true }, (texts.changed(path)), function(found)
				for _, one in ipairs(found) do waiting[#waiting + 1] = one end
				if not shows then shows = around.timers:schedule_after(SHOWS_MS, show_waiting) end
			end, function(now_skipped, is_cut)
				local showing = shows
				if showing then around.timers:cancel_timer(showing) end
				show_waiting()
				if searched ~= with then end_review() end
				running, is_searching, skipped, has_more, checking = nil, false, now_skipped, is_cut, false
				if indexing and now_skipped.by_index and now_skipped.is_checking and not is_again then
					checking = true
					indexing.recheck(function()
						if last == with and is_on and not is_applying and not replaces() and search_again then search_again() end
					end)
				elseif indexing and not now_skipped.by_index and now_skipped.bytes > 0 and not is_cut then indexing.searched() end
				noted:record_change("page")
			end)
		end
		search_again = function() search(true) end
		local function search_soon()
			stop()
			is_searching = typed_in("find") ~= ""
			noted:record_change("page")
			timer = around.timers:schedule_after(WAITS_MS, function() search() end)
		end
		local function show_replacements()
			local own, with, by = review, searched, typed_in("replace")
			if not own or not with then return end
			for i, entry in ipairs(own.edit_set.entries) do
				local one = matched[i]
				if one then put_replacement(entry, one, with, by) end
			end
			own:set_proposal(replaces())
			own:refresh()
		end
		local function set_deletes(so)
			--: is(so, Boolean)
			--: returns()
			deletes = so
			show_replacements()
			noted:record_change("page")
			around.on_state_changed()
		end

		-- Not among the texts of the folder, which are kept with it.
		local kept = keeping.new(nil)
		for _, id in ipairs(TYPED) do
			local first, last = before[id], nil --: is(last, Optional(String))
			local text = type(first) == "string" and first or id == "exclude" and EXCLUDED or ""
			last = text
			typed[id] = kept:get_text_field(id, { text = text, now_ms = around.now_ms, on_text_changed = function(read)
				local now = read()
				if now == last then return end
				last = now
				if id == "replace" then
					deletes = false
					show_replacements()
					noted:record_change("page")
				else search_soon() end
				around.on_state_changed()
			end })
		end

		-- Applying ---------------------------------------------------------------------------------------------------

		local function apply()
			local own = review
			if not own or is_applying or is_searching or not replaces() then return end
			local chosen, count, in_texts, texts_count = {}, 0, {}, 0 --: is(chosen, edit_set.SelectedEntryIndices); is(in_texts, Set(Number))
			for i, entry in ipairs(own.edit_set.entries) do
				local part, one = entry.edit_parts[1], matched[i]
				-- What is replaced by itself isn't a change.
				if part and one and own:get_selected_entries()[i] and part.replacement ~= one.content:sub(one.match.start_byte + 1, one.match.end_byte) then
					chosen[i], count = true, count + 1
					if not in_texts[part.text] then in_texts[part.text], texts_count = true, texts_count + 1 end
				end
			end
			if count == 0 then return around.show_message("Nothing to replace") end
			local find, by = short(typed_in("find")), short(typed_in("replace"))
			is_applying = true
			noted:record_change("page")
			texts.apply(own.edit_set, chosen, function(back, why)
				is_applying = false
				noted:record_change("page")
				if not back then return around.show_message("Can't replace: " .. (why or "")) end
				local step = back --: is(step, texts_at.Back)
				local function go(told)
					--: is(told, Function({ Optional(String) }, {}))
					--: returns()
					step(function(other, wrong_now)
						if other then step = other end
						told(not other and (wrong_now or "The text has changed since the search.") or nil)
					end)
				end
				local change = { text = "replace “" .. find .. "” with “" .. by .. "”", brought = nil, kept = nil, back = go, forth = go } --: is(change, way.Change)
				if by == "" then change.text = "delete “" .. find .. "”" end
				around.did(change)
				local key = around.key("save_all")
				around.show_message(("%s %s in %s, not saved yet. Save all: %s"):format(by == "" and "Deleted" or "Replaced", counted(count, "match", "matches"), counted(texts_count, "file", "files"), key or around.label("save_all")))
				close()
			end)
		end

		-- What is seen ------------------------------------------------------------------------------------------------

		local function status()
			--: returns(String)
			if wrong then return wrong end
			local own, out = review, {} --: is(out, List(String))
			if typed_in("find") == "" then return "" end
			if own then out[1] = own:get_status_text() elseif is_searching then out[1] = "Searching…" else out[1] = "No matches" end
			if own and is_searching then out[#out + 1] = "searching…" end
			if has_more then out[#out + 1] = "only the first " .. file_search.MOST .. " matches are shown" end
			local now = skipped
			if now then
				local counts, all = { hidden = now.hidden, ignored = now.ignored, excluded = now.excluded, binary = now.binary, encoded = now.encoded, large = now.large, unreadable = now.unreadable }, {} --: is(counts, Map(String, Number)); is(all, List(String))
				for _, one in ipairs(SKIPPED) do
					local count = counts[one[1] or ""] or 0
					if count > 0 then all[#all + 1] = count .. " " .. (one[2] or "") end
				end
				if #all > 0 then out[#out + 1] = "skipped: " .. table.concat(all, ", ") end
			end
			if checking then out[#out + 1] = "checking for newer changes…" end
			return table.concat(out, " · ")
		end
		local function is_ready()
			--: returns(Boolean)
			return review ~= nil and not is_searching and not is_applying
		end
		local function can_apply()
			--: returns(Boolean)
			return replaces() and is_ready()
		end
		local function page(sheet)
			--: is(sheet, looks.StyleSheet)
			--: returns(things.Page)
			noted:record_read("page")
			local lines, options = {}, {} --: is(lines, List(things.PageElement)); is(options, List(things.PageElement))
			for _, id in ipairs(TYPED) do
				local field, label = typed[id], LABELS[id] or ""
				if field then
					lines[#lines + 1] = { discriminator = "text", key = id .. "_label", style_rule = sheet[id .. "_label"], text = label }
					lines[#lines + 1] = { discriminator = "field", key = id, style_rule = sheet[id], accessible_name = label, text_field = field, on_editing_ended = function(how)
						if how == "enter" and (id == "find" or id == "include" or id == "exclude") then search() end
					end }
				end
			end
			for _, id in ipairs(CHECKS) do
				options[#options + 1] = { discriminator = "check", key = id, text = LABELS[id] or "", checked_state = checks[id] and "true" or "false", set_checked = function(so)
					checks[id] = so
					search_soon()
					around.on_state_changed()
				end }
			end
			local own = review
			local below = {} --: is(below, List(things.PageElement))
			local function button(key, text, off, press)
				--: is(key, String); is(text, String); is(off, Boolean); is(press, Function({}, {}))
				--: returns()
				below[#below + 1] = { discriminator = "button", key = key, style_rule = sheet.choice, text = text, is_disabled = off, press = press }
			end
			if deletes then
				-- First, so that a second click on "Delete matches…" deletes nothing. It has the same key, so that it gets the keyboard focus from there.
				button("delete", "Cancel", is_applying, function() set_deletes(false) end)
				button("apply", "Delete matches", not can_apply(), apply)
			else
				if replaces() then button("apply", "Replace", not can_apply(), apply) else button("delete", around.label("delete_matches"), not is_ready(), function() set_deletes(true) end) end
				button("close", around.label("close_search"), false, close)
			end
			below[#below + 1] = { discriminator = "text", key = "status", style_rule = sheet.status, text = status(), live_region_politeness = "status" }
			-- Only where it makes a difference that somebody notices.
			local info, now = indexing and indexing.info(), skipped
			if indexing and info and not info.is_done then
				below[#below + 1] = { discriminator = "text", key = "index_state", style_rule = sheet.status, text = info.said }
				button("indexed", around.label("indexed_folders"), false, indexing.open)
			elseif indexing and not info and not is_searching and now and now.bytes > WORTH_INDEXING and indexing.can_add() then
				below[#below + 1] = { discriminator = "text", key = "index_about", style_rule = sheet.status, text = ("Read %.0f MB. An index would take about %.0f MB."):format(now.bytes / 1e6, now.bytes * INDEX_SIZE / 1e6) }
				button("index", around.label("index_folder"), false, indexing.add)
			end
			local top = { { discriminator = "group", key = "typed", style_rule = sheet.typed, children = lines }, { discriminator = "group", key = "options", style_rule = sheet.options, children = options },
				{ discriminator = "group", key = "below", style_rule = sheet.options, children = below } } --: is(top, List(things.PageElement))
			local trouble = own and own:find_error_message()
			if trouble then top[#top + 1] = { discriminator = "text", key = "trouble", style_rule = sheet.status, text = trouble, live_region_politeness = "alert" } end
			if not own then return { title = around.resource.name, style_sheet = sheet, header_elements = top, main_element = { discriminator = "text", key = "nothing", text = "" } } end
			return { title = around.resource.name, style_sheet = sheet, header_elements = top, main_element = own:create_preview_element(), sidebar = own:create_side_panel(sheet.row) }
		end

		local first = typed.find
		if first then
			first:select(0, #first:get_text())
			first:request_focus()
		end
		if typed_in("find") ~= "" then search() end
		local own = { set_text = function(text)
			local field = typed.find
			if not field then return end
			field.edited_text:set_text(text)
			field.edited_text:select_all()
			field:record_change()
		end, page = page, out = function()
			local out = {} --: is(out, Map(String, Json))
			for _, id in ipairs(TYPED) do out[id] = typed_in(id) end
			for _, id in ipairs(CHECKS) do out[id] = checks[id] == true end
			return { discriminator = "object", fields = out }
		end, actions = function()
			noted:record_read("page")
			local out = {} --: is(out, List(invoking.Action))
			local function add(id, run)
				--: is(id, String); is(run, Function({}, {}))
				--: returns()
				out[#out + 1] = { id = id, required_parameters = {}, run = function(_, context)
					run()
					context.finish()
				end }
			end
			if can_apply() then add("apply_changes", apply) elseif is_ready() then add("delete_matches", function() set_deletes(true) end) end
			local active = review and review:get_active_entry_index()
			if active then add("open_match", function() open_match(active) end) end
			add("close_search", close)
			return out
		end, ask = function() if first then first:request_focus() end end, again = search_soon, close = function()
			if not is_on then return end
			is_on = false
			stop()
			end_review()
		end } --: is(own, way.Searching)
		return own
	end
end
