-- Colors by tree-sitter (https://tree-sitter.github.io) and a grammar for each language, as a writing.syntax_highlighter. Each text that is open has a process of its own, to which the kernel refuses nearly everything
-- (sandboxed_process.process): a grammar is a program in C, and how long it takes depends on what is in the text. Typing never waits for it.
--
--   tree_colors(options) -> a Colorer. options: { files, memory, root, start, wake, now_ms, log }: as linux.system has them; languages() -> those that there are by now (writing.languages); places (optional): writing.unpacking's, where grammars can't be loaded from where they are
local broken_code = require("writing.syntax_error_highlighting")
local colorers = require("writing.syntax_highlighter")
local languages = require("writing.languages")
local memories = require("bind.memory")
local on_disk = require("files.file_system")
local processes = require("sandboxed_process.process")
local unclosed = require("writing.unclosed_strings")
local unpacking = require("writing.unpacking")

-- What a process may have: addresses, and shared memory, which its text goes through.
local LIMITS = { max_memory_bytes = 2 ^ 32, max_shared_memory_bytes = 2 ^ 28 }
--: is(LIMITS, processes.SandboxLimits)
-- For how long it may calculate until it's ready, for a whole text, and for what was typed (ms). Who takes longer than that stays plain.
local START_MS, TEXT_MS, TEXT_MS_FOR_BYTE, STEP_MS = 10000, 2000, 0.002, 5000
-- Longer texts stay plain (bytes): a tree takes 40 times as much.
local LONGEST = 2 ^ 25
-- A text that was given up on is tried again once it has changed, but not before this time has passed (ms): twice as long after each failure, up to the second one.
local REST_MS, LONGEST_REST_MS = 2000, 60000
-- As in writing.tree_colors_work.
local MOST, MOST_MISSING = 60000, 1024

--: Options = { unpack_grammars = Optional(unpacking.Places), files = on_disk.Files, memory = memories.Memory, root = String, schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }), start = Function({ processes.SandboxedProcessOptions }, { Optional(processes.SandboxedProcess), Optional(String) }), languages = Function({}, { List(languages.Language) }), log = Function({ String }, {}) }
-- How many unclosed strings are looked for with each change, and how far before the part that is shown such a one can begin (bytes): at first, how many times as far each time, and at most.
local ROUNDS, BACK, BACK_BY, MOST_BACK = 8, 4096, 8, 2 ^ 18

-- patches: where the process has another text (writing.unclosed_strings), and own: edits for that which it doesn't know yet, before `edits`. length: of the text with all edits. rounds, back: see ROUNDS and BACK.
-- One process, and what is under way with it. edits: those it doesn't know yet, since it was given the text.
--: Run = { process = processes.SandboxedProcess, film = on_disk.File, titles = List(String), taken = Map(String, Boolean), names = Map(Number, List(String)), edits = List(colorers.Edit), own = List(colorers.Edit), patches = List(unclosed.Patch), length = Number, rounds = Number, back = Number, is_busy = Boolean, is_over = Boolean }
--: Asked = { from_byte = Number, to_byte = Number, told = colorers.Told, is_new = Boolean }

local function number_bytes(value)
	--: is(value, Number)
	--: returns(String)
	return string.char(value % 256, math.floor(value / 256) % 256, math.floor(value / 65536) % 256, math.floor(value / 16777216) % 256)
end

return function(o)
	--: is(o, Options)

	local function can_be_used(language)
		--: is(language, languages.Language)
		--: returns(Boolean)
		return language.grammar ~= nil and o.files.find_file_type(language.grammar.file) == "file"
	end

	-- The language of the text first, then all that can be in it. more: names of further ones; around: what the text is in besides, or nil.
	local function wanted_of(language, more, around)
		--: is(language, languages.Language); is(more, List(String)); is(around, Optional(String))
		--: returns(List(languages.Language), Map(String, Boolean))
		local all, wanted, taken, at = o.languages(), { language }, { [language.name] = true }, 1
		--: is(wanted, List(languages.Language)); is(taken, Map(String, Boolean))
		local function take(names)
			--: is(names, List(String))
			--: returns()
			for _, name in ipairs(names) do
				local inner = languages.find_by_name(all, name)
				if inner and not taken[inner.name] and can_be_used(inner) then taken[inner.name], wanted[#wanted + 1] = true, inner end
			end
		end
		take(more)
		if around then take({ around }) end
		while wanted[at] do
			local grammar = wanted[at].grammar
			if grammar then take(grammar.within) end
			at = at + 1
		end
		return wanted, taken
	end

	-- What the process gets as its file. where: its libraries, by the files of the languages; one that isn't in it stays as it is.
	local function file_of(wanted, where, around)
		--: is(wanted, List(languages.Language)); is(where, Map(String, String)); is(around, Optional(String))
		--: returns(Optional(on_disk.File), List(String))
		local lines, queries, titles = {}, {}, {}
		--: is(lines, List(String)); is(queries, List(String)); is(titles, List(String))
		for _, one in ipairs(wanted) do
			local grammar = one.grammar
			if grammar then
				local parts = {} --: is(parts, List(String))
				for _, path in ipairs(grammar.queries) do parts[#parts + 1] = o.files.read_file(path) end
				if #parts == 0 then o.log("there is nothing that says how " .. one.label .. " is colored") end
				local inner, marks = o.files.read_file(grammar.inner) or "", broken_code.add_error_patterns(table.concat(parts, "\n"), grammar.first_wins)
				local names = " " .. one.name .. " " .. table.concat(one.also, " "):lower() .. " " .. (one.name == around and "around " or "")
				titles[#titles + 1] = one.label
				for _, line in ipairs({ where[grammar.file] or grammar.file, grammar.symbol, grammar.is_shipped and "1" or "0", grammar.first_wins and "1" or "0", names, tostring(#marks), tostring(#inner) }) do
					lines[#lines + 1] = (line:gsub("\n", " "))
				end
				queries[#queries + 1] = marks .. inner
			end
		end
		local first = table.concat(lines, "\n") .. "\n"
		return o.files.in_memory("languages", ("%d %d\n"):format(#titles, #first) .. first .. table.concat(queries)), titles
	end

	local function open(name, read, around)
		--: is(name, String); is(read, Function({ Number }, { Optional(String) })); is(around, Optional(String))
		--: returns(Optional(colorers.HighlightingSession))
		local wanted = languages.find_by_name(o.languages(), name)
		if not wanted or not can_be_used(wanted) then return nil end
		local language = wanted --: is(language, languages.Language)
		-- run: nil while the text is given up on
		local run, asked, more, failures, said, is_closed, is_waiting = nil, nil, {}, 0, nil, false, false
		--: is(run, Optional(Run)); is(asked, Optional(Asked)); is(more, List(String)); is(failures, Number); is(said, Optional(String)); is(is_closed, Boolean); is(is_waiting, Boolean)
		local rests_until = 0
		local begin

		local function finish()
			--: returns()
			local now = run
			if not now then return end
			run, now.is_over = nil, true
			now.process:close()
			now.film:close()
		end
		-- Until it has changed and some time has passed. Why is written once.
		local function give_up(trouble)
			--: is(trouble, Optional(String))
			--: returns()
			finish()
			failures = failures + 1
			rests_until = o.now_ms() + math.min(LONGEST_REST_MS, REST_MS * 2 ^ (failures - 1))
			if trouble and trouble ~= said then o.log("no colors: " .. trouble) end
			said = trouble or said
		end

		-- Into the file that both sides have. It reads nothing there while it isn't asked anything.
		local function write(now, bytes)
			--: is(now, Run); is(bytes, String)
			--: returns(Boolean)
			return now.film:seek(0) and now.film:write(o.memory.view(bytes)) or false
		end
		-- Whoever has taken the process over can say anything, so all of it is looked at.
		local function read_marks(now, found, from, to)
			--: is(now, Run); is(found, Number); is(from, Number); is(to, Number)
			--: returns(Optional(List(colorers.HighlightedRange)))
			if found < 0 or found > MOST then return nil end
			local room, marks, at = o.memory.UInt32s(math.max(1, found * 3)), {}, from
			--: is(marks, List(colorers.HighlightedRange))
			if found > 0 and not now.process:read_from_shared_memory(0, room:bytes()) then return nil end
			for i = 0, found - 1 do
				local a, b, id = room:get(i * 3), room:get(i * 3 + 1), room:get(i * 3 + 2)
				local list = now.names[math.floor(id / 65536)]
				local called = list and list[id % 65536 + 1]
				if a < at or b <= a or b > to or not called then return nil end
				marks[#marks + 1], at = { from_byte = a, to_byte = b, name = called }, b
			end
			return marks
		end
		-- Whether the text has parts in languages that are known here and not to the process. They are in `more` then.
		local function lacks(now, at, length)
			--: is(now, Run); is(at, Number); is(length, Number)
			--: returns(Boolean)
			if length <= 0 or length > MOST_MISSING then return false end
			local room, all, before = o.memory.Bytes(length), o.languages(), #more
			if not now.process:read_from_shared_memory(at, room) then return false end
			for one in room:text(0, length):gmatch("%S+") do
				local inner = languages.find_by_name(all, one)
				if inner and not now.taken[inner.name] and can_be_used(inner) then now.taken[inner.name], more[#more + 1] = true, inner.name end
			end
			return #more > before
		end

		-- Undoes the patches on the lines that the edits change, and moves the others along.
		local function unpatch(now)
			--: is(now, Run)
			--: returns()
			local kept = {} --: is(kept, List(unclosed.Patch))
			for _, patch in ipairs(now.patches) do
				local by, is_touched = 0, false
				for _, edit in ipairs(now.edits) do
					if edit.start_byte + edit.removed < patch.from + by then by = by + #edit.added - edit.removed
					elseif edit.start_byte <= patch.to + by then
						is_touched = true
						break
					end
				end
				if is_touched then now.own[#now.own + 1] = { start_byte = patch.at, removed = #patch.is, added = patch.was }
				else kept[#kept + 1] = { at = patch.at + by, was = patch.was, is = patch.is, from = patch.from + by, to = patch.to + by } end
			end
			now.patches = kept
		end
		-- Whether something has to be asked again before the marks are told, because of a string that isn't closed.
		local function mends(now, marks, from, to)
			--: is(now, Run); is(marks, List(colorers.HighlightedRange)); is(from, Number); is(to, Number)
			--: returns(Boolean)
			local quotes = language.grammar and language.grammar.short_strings
			if not quotes or now.rounds >= ROUNDS then return false end
			local text, first = read(LONGEST), marks[1]
			-- It may be ahead of the changes that were told.
			if not text or #text ~= now.length then return false end
			if first and from > 0 and first.from_byte == from and now.back < MOST_BACK and first.name:find("^string") and text:sub(from + 1, first.to_byte):find("\n") then
				now.back = now.back == 0 and BACK or now.back * BACK_BY
				return true
			end
			local patch = unclosed.find_patch(text, marks, quotes) or unclosed.loose(text, marks, quotes, from, to)
			if not patch then return false end
			-- Tried already, and it's still no string.
			for _, one in ipairs(now.patches) do if one.from == patch.from then return false end end
			now.patches[#now.patches + 1], now.own[#now.own + 1] = patch, { start_byte = patch.at, removed = #patch.was, added = patch.is }
			now.rounds, now.back = now.rounds + 1, 0
			return true
		end

		local go_on
		function go_on(now)
			--: is(now, Run)
			--: returns()
			local part = asked
			if now.is_busy or now.is_over or not part or not part.is_new and #now.edits == 0 then return end
			if #now.edits > 0 then unpatch(now) end
			local parts, added, size = {}, {}, 0
			--: is(parts, List(String)); is(added, List(String))
			local edits = now.own --: is(edits, List(colorers.Edit))
			for _, edit in ipairs(now.edits) do edits[#edits + 1] = edit end
			for i, edit in ipairs(edits) do
				parts[i], added[i] = number_bytes(edit.start_byte) .. number_bytes(edit.removed) .. number_bytes(#edit.added), edit.added
				size = size + 12 + #edit.added
			end
			local number = #edits
			if number > 0 and not write(now, table.concat(parts) .. table.concat(added)) then return give_up("no room for what was typed") end
			local from, to = math.max(0, part.from_byte - now.back), part.to_byte
			now.edits, now.own, now.is_busy, part.is_new = {}, {}, true, false
			now.process:send_request({ number, size, from, to }, "find", STEP_MS, function(answer, trouble)
				now.is_busy = false
				if now.is_over then return end
				if not answer then return give_up(trouble) end
				local count = answer.numbers[1] or -1
				local marks = read_marks(now, count, from, to)
				if not marks then return give_up("its process said something impossible") end
				failures, said = 0, nil
				local has_more = lacks(now, count * 12, answer.numbers[2] or 0)
				local latest = asked
				if latest and not latest.is_new and not has_more and #now.edits == 0 and mends(now, marks, from, to) then
					latest.is_new = true
					return go_on(now)
				end
				now.rounds, now.back = 0, 0
				marks = unclosed.widen(marks, now.patches, to)
				-- They are of the text as it was when it was asked. The edits since then stay for the next time.
				if latest and not latest.is_new then latest.told(#now.edits > 0 and colorers.apply_edits(marks, now.edits) or marks, has_more) end
				if now.is_over then return end
				if has_more then
					finish()
					if latest then latest.is_new = true end
					return begin()
				end
				go_on(now)
			end)
		end

		local function send_text(now, text)
			--: is(now, Run); is(text, String)
			--: returns()
			if not write(now, text) then return give_up("no room for the text") end
			now.process:send_request({ #text }, "text", math.ceil(TEXT_MS + #text * TEXT_MS_FOR_BYTE), function(done, trouble)
				if now.is_over then return end
				if not done then return give_up(trouble) end
				now.is_busy = false
				go_on(now)
			end)
		end
		-- One after the other: each answer is written over the one before it.
		local ask_names
		function ask_names(now, text, i)
			--: is(now, Run); is(text, String); is(i, Number)
			--: returns()
			if i > #now.titles then return send_text(now, text) end
			now.process:send_request({ i }, "names", STEP_MS, function(answer, trouble)
				if now.is_over then return end
				if not answer then return give_up(trouble) end
				local size, number = answer.numbers[1] or -1, answer.numbers[2] or 0
				local called = now.titles[i] or ""
				if size < 0 then o.log("no colors for " .. called .. ": its grammar can't be used here") end
				for j, what in ipairs({ "the colors", "the parts in other languages" }) do
					local mistake = answer.numbers[j + 2] or 0
					if mistake > 0 then o.log(("the query for %s of %s isn't used: at byte %d there is a mistake"):format(what, called, mistake)) end
				end
				if size >= 0 and size < 65536 then
					local room, list = o.memory.Bytes(math.max(1, size)), {}
					--: is(list, List(String))
					if now.process:read_from_shared_memory(0, room) then
						for one in room:text(0, size):gmatch("([^%z]*)%z") do list[#list + 1] = one end
						now.names[number] = list
					end
				end
				ask_names(now, text, i + 1)
			end)
		end

		local is_unpacking = false
		local function start(wanted, taken, where)
			--: is(wanted, List(languages.Language)); is(taken, Map(String, Boolean)); is(where, Map(String, String))
			--: returns()
			local text = read(LONGEST)
			-- It may become shorter.
			if not text or #text > LONGEST then return give_up(nil) end
			local film, titles = file_of(wanted, where, around)
			if not film then return give_up("no room for the languages") end
			local process, why = o.start({ module_folder_path = o.root .. "/lua/", module_name = "writing/tree_colors_work", libraries = { "colors" }, input_file = film, readable_file_paths = {}, limits = LIMITS, max_start_cpu_ms = START_MS })
			if not process then
				film:close()
				return give_up(why or "")
			end
			local now = { process = process, film = film, titles = titles, taken = taken, names = {}, edits = {}, own = {}, patches = {}, length = #text, rounds = 0, back = 0, is_busy = true, is_over = false }
			--: is(now, Run)
			run = now
			ask_names(now, text, 1)
		end
		function begin()
			--: returns()
			local places = o.unpack_grammars
			local wanted, taken = wanted_of(language, more, around)
			if not places then return start(wanted, taken, {}) end
			local files = {} --: is(files, List(String))
			for _, one in ipairs(wanted) do if one.grammar then files[#files + 1] = one.grammar.file end end
			is_unpacking = true
			places(files, function(where)
				is_unpacking = false
				if not is_closed then start(wanted, taken, where) end
			end)
		end
		local function try_again()
			--: returns()
			is_waiting = false
			if not run and not is_closed and not is_unpacking then begin() end
		end

		begin()
		return {
			change = function(new)
				--: is(new, List(colorers.Edit))
				if is_closed then return end
				local part, now = asked, run
				for _, edit in ipairs(new) do
					local by = #edit.added - edit.removed
					if now then now.edits[#now.edits + 1], now.length = edit, now.length + by end
					if part and part.from_byte > edit.start_byte then part.from_byte = math.max(edit.start_byte, part.from_byte + by) end
					if part and part.to_byte >= edit.start_byte then part.to_byte = math.max(edit.start_byte, part.to_byte + by) end
				end
				if now then return go_on(now) end
				if part then part.is_new = true end
				-- Not at once: read() may already give what the next change will be about.
				if not is_waiting then
					is_waiting = true
					o.schedule(try_again, math.max(rests_until, o.now_ms() + 1))
				end
			end,
			ask = function(from, to, told)
				--: is(from, Number); is(to, Number); is(told, colorers.Told)
				asked = { from_byte = from, to_byte = to, told = told, is_new = true }
				if run then go_on(run) end
			end,
			close = function()
				is_closed = true
				finish()
				o.schedule(try_again, nil)
			end,
		}
	end
	local colorer = { open = open } --: is(colorer, colorers.Colorer)
	return colorer
end
