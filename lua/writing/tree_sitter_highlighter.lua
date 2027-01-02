-- A syntax highlighter that uses tree-sitter (https://tree-sitter.github.io) with a grammar for each language.
--
-- Each open text has its own sandboxed process (sandboxed_process.process), because a grammar is a C program, and how long it takes depends
-- on the text. Editing never waits for it.
local syntax_error_highlighting = require("writing.syntax_error_highlighting")
local syntax_highlighter = require("writing.syntax_highlighter")
local languages = require("writing.languages")
local memories = require("bind.memory")
local file_system = require("files.file_system")
local sandboxed_process = require("sandboxed_process.process")
local unclosed_strings = require("writing.unclosed_strings")
local grammar_unpacker = require("writing.grammar_unpacker")

-- The limits of the process. The text is passed through shared memory.
local SANDBOX_LIMITS = { max_memory_bytes = 2 ^ 32, max_shared_memory_bytes = 2 ^ 28 }
--: is(SANDBOX_LIMITS, sandboxed_process.SandboxLimits)
-- The time limits (ms) for the start, for a whole text (plus a time for each byte), and for each other request. If one is exceeded, the
-- text isn't highlighted.
local START_TIMEOUT_MS, TEXT_TIMEOUT_MS, TEXT_TIMEOUT_MS_PER_BYTE, REQUEST_TIMEOUT_MS = 10000, 2000, 0.002, 5000
-- The maximum size of a text (bytes). A syntax tree takes about 40 times as much memory.
local MAX_TEXT_BYTES = 2 ^ 25
-- After a failure, the text is only tried again when it has changed and this time has passed. The time doubles with each failure, from
-- RETRY_DELAY_MS up to MAX_RETRY_DELAY_MS.
local RETRY_DELAY_MS, MAX_RETRY_DELAY_MS = 2000, 60000
-- The same values as in writing.sandboxed_tree_sitter.
local MAX_RANGE_COUNT, MAX_MISSING_NAMES_BYTES = 60000, 1024

-- list_languages(): Returns the languages that are known now. unpack_grammars: Of writing.grammar_unpacker, if the system can't load
-- compressed libraries.
--: TreeSitterHighlighterOptions = { unpack_grammars = Optional(grammar_unpacker.UnpackGrammars), files = file_system.FileSystem, memory = memories.Memory, root = String, schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }), start = Function({ sandboxed_process.SandboxedProcessOptions }, { Optional(sandboxed_process.SandboxedProcess), Optional(String) }), list_languages = Function({}, { List(languages.Language) }), log = Function({ String }, {}) }
--: is_data_type(TreeSitterHighlighterOptions)
-- MAX_PATCH_ROUNDS: The maximum number of unclosed strings that are searched for after each change.
-- FIRST_EXTRA_BYTES, EXTRA_BYTES_FACTOR, MAX_EXTRA_BYTES: How far (bytes) before the requested part the search for the start of such a
-- string begins, the factor for each further attempt, and the maximum.
local MAX_PATCH_ROUNDS, FIRST_EXTRA_BYTES, EXTRA_BYTES_FACTOR, MAX_EXTRA_BYTES = 8, 4096, 8, 2 ^ 18

-- One process. unsent_edits: Edits that it doesn't have yet. patches: Where its text differs from the real one (writing.unclosed_strings).
-- unsent_patch_edits: The edits for those that it doesn't have yet, to be sent before unsent_edits. text_byte_count: The size of the text
-- after all edits. patch_round_count, extra_start_bytes: See MAX_PATCH_ROUNDS and FIRST_EXTRA_BYTES.
--: HighlightingRun = { process = sandboxed_process.SandboxedProcess, shared_file = file_system.OpenFile, language_display_names = List(String), loaded_languages = Map(String, Boolean), highlight_names_by_language = Map(Number, List(String)), unsent_edits = List(syntax_highlighter.HighlighterEdit), unsent_patch_edits = List(syntax_highlighter.HighlighterEdit), patches = List(unclosed_strings.ClosingPatch), text_byte_count = Number, patch_round_count = Number, extra_start_bytes = Number, is_busy = Boolean, is_over = Boolean }
--: HighlightRequest = { start_byte = Number, end_byte = Number, callback = syntax_highlighter.HighlightCallback, is_new = Boolean }

local function encode_uint32(value)
	--: is(value, Number)
	--: returns(String)
	return string.char(value % 256, math.floor(value / 256) % 256, math.floor(value / 65536) % 256, math.floor(value / 16777216) % 256)
end

local M = {}

function M.create_tree_sitter_highlighter(options)
	--: is(options, TreeSitterHighlighterOptions)
	--: returns(syntax_highlighter.SyntaxHighlighter)

	local function can_be_used(language)
		--: is(language, languages.Language)
		--: returns(Boolean)
		return language.grammar ~= nil and options.files.find_file_type(language.grammar.library_path) == "file"
	end

	-- Returns the language of the text and then all languages that can be within it, and their names.
	-- additional_names: The names of further languages. surrounding_language_name: The other language of a template, or nil.
	local function list_needed_languages(language, additional_names, surrounding_language_name)
		--: is(language, languages.Language); is(additional_names, List(String)); is(surrounding_language_name, Optional(String))
		--: returns(List(languages.Language), Map(String, Boolean))
		local known_languages, needed_languages, included_names, index = options.list_languages(), { language }, { [language.name] = true }, 1
		--: is(needed_languages, List(languages.Language)); is(included_names, Map(String, Boolean))
		local function add_languages(names)
			--: is(names, List(String))
			--: returns()
			for _, name in ipairs(names) do
				local injected_language = languages.find_language_by_name(known_languages, name)
				if injected_language and not included_names[injected_language.name] and can_be_used(injected_language) then included_names[injected_language.name], needed_languages[#needed_languages + 1] = true, injected_language end
			end
		end
		add_languages(additional_names)
		if surrounding_language_name then add_languages({ surrounding_language_name }) end
		while needed_languages[index] do
			local grammar = needed_languages[index].grammar
			if grammar then add_languages(grammar.commonly_injected_languages) end
			index = index + 1
		end
		return needed_languages, included_names
	end

	-- Returns the input file of the process, in the format that writing.sandboxed_tree_sitter describes, and the display names of the
	-- languages.
	-- library_paths: The paths of unpacked libraries by the original paths.
	local function create_input_file(needed_languages, library_paths, surrounding_language_name)
		--: is(needed_languages, List(languages.Language)); is(library_paths, Map(String, String)); is(surrounding_language_name, Optional(String))
		--: returns(Optional(file_system.OpenFile), List(String))
		local lines, queries, display_names = {}, {}, {}
		--: is(lines, List(String)); is(queries, List(String)); is(display_names, List(String))
		for _, needed_language in ipairs(needed_languages) do
			local grammar = needed_language.grammar
			if grammar then
				local parts = {} --: is(parts, List(String))
				for _, path in ipairs(grammar.highlight_query_paths) do parts[#parts + 1] = options.files.read_file(path) end
				if #parts == 0 then options.log("there is nothing that says how " .. needed_language.display_name .. " is colored") end
				local injection_query, highlight_query = options.files.read_file(grammar.injection_query_path) or "", syntax_error_highlighting.add_error_patterns(table.concat(parts, "\n"), grammar.first_pattern_wins)
				local alias_text = " " .. needed_language.name .. " " .. table.concat(needed_language.aliases, " "):lower() .. " " .. (needed_language.name == surrounding_language_name and "around " or "")
				display_names[#display_names + 1] = needed_language.display_name
				for _, line in ipairs({ library_paths[grammar.library_path] or grammar.library_path, grammar.function_name, grammar.is_shipped and "1" or "0", grammar.first_pattern_wins and "1" or "0", alias_text, tostring(#highlight_query), tostring(#injection_query) }) do
					lines[#lines + 1] = (line:gsub("\n", " "))
				end
				queries[#queries + 1] = highlight_query .. injection_query
			end
		end
		local language_lines = table.concat(lines, "\n") .. "\n"
		return options.files.create_memory_file("languages", ("%d %d\n"):format(#display_names, #language_lines) .. language_lines .. table.concat(queries)), display_names
	end

	local function open_session(language_name, read_text, surrounding_language_name)
		--: is(language_name, String); is(read_text, Function({ Number }, { Optional(String) })); is(surrounding_language_name, Optional(String))
		--: returns(Optional(syntax_highlighter.HighlightingSession))
		local found_language = languages.find_language_by_name(options.list_languages(), language_name)
		if not found_language or not can_be_used(found_language) then return nil end
		local language = found_language --: is(language, languages.Language)
		-- current_run: nil while there is no process, for example after a failure.
		local current_run, last_request, additional_names, failure_count, logged_error, is_closed, is_waiting = nil, nil, {}, 0, nil, false, false
		--: is(current_run, Optional(HighlightingRun)); is(last_request, Optional(HighlightRequest)); is(additional_names, List(String)); is(failure_count, Number); is(logged_error, Optional(String)); is(is_closed, Boolean); is(is_waiting, Boolean)
		local retry_time_ms = 0
		local unpack_and_start

		local function stop_process()
			--: returns()
			local run = current_run
			if not run then return end
			current_run, run.is_over = nil, true
			run.process:close()
			run.shared_file:close()
		end
		-- Logs each error message only once in a row.
		local function give_up(error_message)
			--: is(error_message, Optional(String))
			--: returns()
			stop_process()
			failure_count = failure_count + 1
			retry_time_ms = options.now_ms() + math.min(MAX_RETRY_DELAY_MS, RETRY_DELAY_MS * 2 ^ (failure_count - 1))
			if error_message and error_message ~= logged_error then options.log("no colors: " .. error_message) end
			logged_error = error_message or logged_error
		end

		-- Writes to the file that the process also has open. The process only reads it while it answers a request.
		local function write_input(run, content)
			--: is(run, HighlightingRun); is(content, String)
			--: returns(Boolean)
			return run.shared_file:seek(0) and run.shared_file:write(options.memory.view(content)) or false
		end
		-- Validates everything, because a text or a grammar could have taken over the process. Returns nil if the answer is invalid.
		local function read_ranges(run, range_count, start_byte, end_byte)
			--: is(run, HighlightingRun); is(range_count, Number); is(start_byte, Number); is(end_byte, Number)
			--: returns(Optional(List(syntax_highlighter.HighlightedRange)))
			if range_count < 0 or range_count > MAX_RANGE_COUNT then return nil end
			local buffer, ranges, previous_end_byte = options.memory.UInt32s(math.max(1, range_count * 3)), {}, start_byte
			--: is(ranges, List(syntax_highlighter.HighlightedRange))
			if range_count > 0 and not run.process:read_from_shared_memory(0, buffer:bytes()) then return nil end
			for i = 0, range_count - 1 do
				local range_start, range_end, highlight_id = buffer:get(i * 3), buffer:get(i * 3 + 1), buffer:get(i * 3 + 2)
				local names = run.highlight_names_by_language[math.floor(highlight_id / 65536)]
				local highlight_name = names and names[highlight_id % 65536 + 1]
				if range_start < previous_end_byte or range_end <= range_start or range_end > end_byte or not highlight_name then return nil end
				ranges[#ranges + 1], previous_end_byte = { start_byte = range_start, end_byte = range_end, highlight_name = highlight_name }, range_end
			end
			return ranges
		end
		-- Adds the languages that the text contains and the process doesn't have to additional_names. Returns whether there are any.
		local function add_missing_languages(run, offset, byte_count)
			--: is(run, HighlightingRun); is(offset, Number); is(byte_count, Number)
			--: returns(Boolean)
			if byte_count <= 0 or byte_count > MAX_MISSING_NAMES_BYTES then return false end
			local buffer, known_languages, previous_count = options.memory.Bytes(byte_count), options.list_languages(), #additional_names
			if not run.process:read_from_shared_memory(offset, buffer) then return false end
			for name in buffer:text(0, byte_count):gmatch("%S+") do
				local missing_language = languages.find_language_by_name(known_languages, name)
				if missing_language and not run.loaded_languages[missing_language.name] and can_be_used(missing_language) then run.loaded_languages[missing_language.name], additional_names[#additional_names + 1] = true, missing_language.name end
			end
			return #additional_names > previous_count
		end

		-- Undoes the patches in lines that the edits change, and moves the others.
		local function remove_edited_patches(run)
			--: is(run, HighlightingRun)
			--: returns()
			local kept_patches = {} --: is(kept_patches, List(unclosed_strings.ClosingPatch))
			for _, patch in ipairs(run.patches) do
				local offset_change, is_edited = 0, false
				for _, edit in ipairs(run.unsent_edits) do
					if edit.start_byte + edit.removed_byte_count < patch.string_start_byte + offset_change then offset_change = offset_change + #edit.added_text - edit.removed_byte_count
					elseif edit.start_byte <= patch.line_end_byte + offset_change then
						is_edited = true
						break
					end
				end
				if is_edited then run.unsent_patch_edits[#run.unsent_patch_edits + 1] = { start_byte = patch.patched_start_byte, removed_byte_count = #patch.patched_text, added_text = patch.original_text }
				else kept_patches[#kept_patches + 1] = { patched_start_byte = patch.patched_start_byte + offset_change, original_text = patch.original_text, patched_text = patch.patched_text, string_start_byte = patch.string_start_byte + offset_change, line_end_byte = patch.line_end_byte + offset_change } end
			end
			run.patches = kept_patches
		end
		-- Adds a patch if a string isn't closed. Returns whether the ranges have to be requested again before they are reported.
		local function patch_unclosed_string(run, ranges, start_byte, end_byte)
			--: is(run, HighlightingRun); is(ranges, List(syntax_highlighter.HighlightedRange)); is(start_byte, Number); is(end_byte, Number)
			--: returns(Boolean)
			local quotes = language.grammar and language.grammar.single_line_string_quotes
			if not quotes or run.patch_round_count >= MAX_PATCH_ROUNDS then return false end
			local text, first_range = read_text(MAX_TEXT_BYTES), ranges[1]
			-- read_text can already return a text whose edits weren't reported yet.
			if not text or #text ~= run.text_byte_count then return false end
			if first_range and start_byte > 0 and first_range.start_byte == start_byte and run.extra_start_bytes < MAX_EXTRA_BYTES and first_range.highlight_name:find("^string") and text:sub(start_byte + 1, first_range.end_byte):find("\n") then
				run.extra_start_bytes = run.extra_start_bytes == 0 and FIRST_EXTRA_BYTES or run.extra_start_bytes * EXTRA_BYTES_FACTOR
				return true
			end
			local patch = unclosed_strings.find_patch_for_marked_string(text, ranges, quotes) or unclosed_strings.find_patch_for_unmarked_quote(text, ranges, quotes, start_byte, end_byte)
			if not patch then return false end
			-- The string is already patched, and the grammar still doesn't recognize it.
			for _, other_patch in ipairs(run.patches) do if other_patch.string_start_byte == patch.string_start_byte then return false end end
			run.patches[#run.patches + 1], run.unsent_patch_edits[#run.unsent_patch_edits + 1] = patch, { start_byte = patch.patched_start_byte, removed_byte_count = #patch.original_text, added_text = patch.patched_text }
			run.patch_round_count, run.extra_start_bytes = run.patch_round_count + 1, 0
			return true
		end

		local send_next_request
		function send_next_request(run)
			--: is(run, HighlightingRun)
			--: returns()
			local request = last_request
			if run.is_busy or run.is_over or not request or not request.is_new and #run.unsent_edits == 0 then return end
			if #run.unsent_edits > 0 then remove_edited_patches(run) end
			local edit_headers, added_texts, byte_count = {}, {}, 0
			--: is(edit_headers, List(String)); is(added_texts, List(String))
			local edits = run.unsent_patch_edits --: is(edits, List(syntax_highlighter.HighlighterEdit))
			for _, edit in ipairs(run.unsent_edits) do edits[#edits + 1] = edit end
			for i, edit in ipairs(edits) do
				edit_headers[i], added_texts[i] = encode_uint32(edit.start_byte) .. encode_uint32(edit.removed_byte_count) .. encode_uint32(#edit.added_text), edit.added_text
				byte_count = byte_count + 12 + #edit.added_text
			end
			local edit_count = #edits
			if edit_count > 0 and not write_input(run, table.concat(edit_headers) .. table.concat(added_texts)) then return give_up("no room for what was typed") end
			local start_byte, end_byte = math.max(0, request.start_byte - run.extra_start_bytes), request.end_byte
			run.unsent_edits, run.unsent_patch_edits, run.is_busy, request.is_new = {}, {}, true, false
			run.process:send_request({ edit_count, byte_count, start_byte, end_byte }, "find", REQUEST_TIMEOUT_MS, function(answer, error_message)
				run.is_busy = false
				if run.is_over then return end
				if not answer then return give_up(error_message) end
				local range_count = answer.numbers[1] or -1
				local ranges = read_ranges(run, range_count, start_byte, end_byte)
				if not ranges then return give_up("its process said something impossible") end
				failure_count, logged_error = 0, nil
				local has_new_languages = add_missing_languages(run, range_count * 12, answer.numbers[2] or 0)
				local latest_request = last_request
				if latest_request and not latest_request.is_new and not has_new_languages and #run.unsent_edits == 0 and patch_unclosed_string(run, ranges, start_byte, end_byte) then
					latest_request.is_new = true
					return send_next_request(run)
				end
				run.patch_round_count, run.extra_start_bytes = 0, 0
				ranges = unclosed_strings.extend_ranges_to_line_ends(ranges, run.patches, end_byte)
				-- The ranges are for the text of the request, so apply the edits since then. These are sent with the next request.
				if latest_request and not latest_request.is_new then latest_request.callback(#run.unsent_edits > 0 and syntax_highlighter.move_ranges_by_edits(ranges, run.unsent_edits) or ranges, has_new_languages) end
				if run.is_over then return end
				if has_new_languages then
					stop_process()
					if latest_request then latest_request.is_new = true end
					return unpack_and_start()
				end
				send_next_request(run)
			end)
		end

		local function send_text(run, text)
			--: is(run, HighlightingRun); is(text, String)
			--: returns()
			if not write_input(run, text) then return give_up("no room for the text") end
			run.process:send_request({ #text }, "text", math.ceil(TEXT_TIMEOUT_MS + #text * TEXT_TIMEOUT_MS_PER_BYTE), function(answer, error_message)
				if run.is_over then return end
				if not answer then return give_up(error_message) end
				run.is_busy = false
				send_next_request(run)
			end)
		end
		local request_highlight_names
		-- Requests the highlight names of one language after the other, because each answer overwrites the previous one.
		function request_highlight_names(run, text, language_index)
			--: is(run, HighlightingRun); is(text, String); is(language_index, Number)
			--: returns()
			if language_index > #run.language_display_names then return send_text(run, text) end
			run.process:send_request({ language_index }, "names", REQUEST_TIMEOUT_MS, function(answer, error_message)
				if run.is_over then return end
				if not answer then return give_up(error_message) end
				local byte_count, language_number = answer.numbers[1] or -1, answer.numbers[2] or 0
				local display_name = run.language_display_names[language_index] or ""
				if byte_count < 0 then options.log("no colors for " .. display_name .. ": its grammar can't be used here") end
				for query_index, query_description in ipairs({ "the colors", "the parts in other languages" }) do
					local error_position = answer.numbers[query_index + 2] or 0
					if error_position > 0 then options.log(("the query for %s of %s isn't used: at byte %d there is a mistake"):format(query_description, display_name, error_position)) end
				end
				if byte_count >= 0 and byte_count < 65536 then
					local buffer, names = options.memory.Bytes(math.max(1, byte_count)), {}
					--: is(names, List(String))
					if run.process:read_from_shared_memory(0, buffer) then
						for name in buffer:text(0, byte_count):gmatch("([^%z]*)%z") do names[#names + 1] = name end
						run.highlight_names_by_language[language_number] = names
					end
				end
				request_highlight_names(run, text, language_index + 1)
			end)
		end

		local is_unpacking = false
		local function start_process(needed_languages, included_names, library_paths)
			--: is(needed_languages, List(languages.Language)); is(included_names, Map(String, Boolean)); is(library_paths, Map(String, String))
			--: returns()
			local text = read_text(MAX_TEXT_BYTES)
			-- Without a report: the text is tried again after it has changed, and may be shorter then.
			if not text or #text > MAX_TEXT_BYTES then return give_up(nil) end
			local input_file, display_names = create_input_file(needed_languages, library_paths, surrounding_language_name)
			if not input_file then return give_up("no room for the languages") end
			local process, error_message = options.start({ module_folder_path = options.root .. "/lua/", module_name = "writing/sandboxed_tree_sitter", libraries = { "colors" }, input_file = input_file, readable_file_paths = {}, limits = SANDBOX_LIMITS, max_start_cpu_ms = START_TIMEOUT_MS })
			if not process then
				input_file:close()
				return give_up(error_message or "")
			end
			local run = { process = process, shared_file = input_file, language_display_names = display_names, loaded_languages = included_names, highlight_names_by_language = {}, unsent_edits = {}, unsent_patch_edits = {}, patches = {}, text_byte_count = #text, patch_round_count = 0, extra_start_bytes = 0, is_busy = true, is_over = false }
			--: is(run, HighlightingRun)
			current_run = run
			request_highlight_names(run, text, 1)
		end
		function unpack_and_start()
			--: returns()
			local unpack_grammars = options.unpack_grammars
			local needed_languages, included_names = list_needed_languages(language, additional_names, surrounding_language_name)
			if not unpack_grammars then return start_process(needed_languages, included_names, {}) end
			local grammar_paths = {} --: is(grammar_paths, List(String))
			for _, needed_language in ipairs(needed_languages) do if needed_language.grammar then grammar_paths[#grammar_paths + 1] = needed_language.grammar.library_path end end
			is_unpacking = true
			unpack_grammars(grammar_paths, function(library_paths)
				is_unpacking = false
				if not is_closed then start_process(needed_languages, included_names, library_paths) end
			end)
		end
		local function retry()
			--: returns()
			is_waiting = false
			if not current_run and not is_closed and not is_unpacking then unpack_and_start() end
		end

		unpack_and_start()
		return {
			apply_edits = function(edits)
				--: is(edits, List(syntax_highlighter.HighlighterEdit))
				if is_closed then return end
				local request, run = last_request, current_run
				for _, edit in ipairs(edits) do
					local offset_change = #edit.added_text - edit.removed_byte_count
					if run then run.unsent_edits[#run.unsent_edits + 1], run.text_byte_count = edit, run.text_byte_count + offset_change end
					if request and request.start_byte > edit.start_byte then request.start_byte = math.max(edit.start_byte, request.start_byte + offset_change) end
					if request and request.end_byte >= edit.start_byte then request.end_byte = math.max(edit.start_byte, request.end_byte + offset_change) end
				end
				if run then return send_next_request(run) end
				if request then request.is_new = true end
				-- Not immediately, because read_text can already return a text whose edits weren't reported yet.
				if not is_waiting then
					is_waiting = true
					options.schedule(retry, math.max(retry_time_ms, options.now_ms() + 1))
				end
			end,
			request_highlights = function(start_byte, end_byte, callback)
				--: is(start_byte, Number); is(end_byte, Number); is(callback, syntax_highlighter.HighlightCallback)
				last_request = { start_byte = start_byte, end_byte = end_byte, callback = callback, is_new = true }
				if current_run then send_next_request(current_run) end
			end,
			close = function()
				is_closed = true
				stop_process()
				options.schedule(retry, nil)
			end,
		}
	end
	local highlighter = { open_session = open_session } --: is(highlighter, syntax_highlighter.SyntaxHighlighter)
	return highlighter
end

return M
