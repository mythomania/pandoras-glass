-- Colors by tree-sitter (https://tree-sitter.github.io) and a grammar for each language, as a writing.colorer. Each text that is open has a process of its own, to which the kernel refuses nearly everything
-- (locked.process): a grammar is a program in C, and how long it takes depends on what is in the text. Typing never waits for it.
--
--   tree_colors(options) -> a Colorer. options: { files, memory, root, start, wake, now_ms, log }: as linux.system has them; languages() -> those that there are by now (writing.languages)
local colorers = require("writing.colorer")
local languages = require("writing.languages")
local lock = require("locked.lock")
local memories = require("bind.memory")
local on_disk = require("files.on_disk")
local processes = require("locked.process")

-- What a process may have: addresses, and shared memory, which its text goes through.
local LIMITS = { memory = 2 ^ 32, file = 2 ^ 28 }
--: is(LIMITS, lock.Limits)
-- For how long it may calculate until it's ready, for a whole text, and for what was typed (ms). Who takes longer than that stays plain.
local START_MS, TEXT_MS, TEXT_MS_FOR_BYTE, STEP_MS = 10000, 2000, 0.002, 5000
-- Longer texts stay plain (bytes): a tree takes 40 times as much.
local LONGEST = 2 ^ 25
-- As in writing.tree_colors_work.
local MOST = 60000

--: Options = { files = on_disk.Files, memory = memories.Memory, root = String, start = Function({ processes.Work }, { Optional(processes.Process), Optional(String) }), languages = Function({}, { List(languages.Language) }), log = Function({ String }, {}) }
--: Asked = { from_byte = Number, to_byte = Number, told = colorers.Told, is_new = Boolean }

local function number_bytes(value)
	--: is(value, Number)
	return string.char(value % 256, math.floor(value / 256) % 256, math.floor(value / 65536) % 256, math.floor(value / 16777216) % 256)
end

return function(o)
	--: is(o, Options)

	-- What the process gets as its file: the language of the text first, then all that can be in it.
	local function file_of(language)
		--: is(language, languages.Language)
		local all, wanted, taken = o.languages(), { language }, { [language.name] = true }
		--: is(wanted, List(languages.Language)); is(taken, Map(String, Boolean))
		local at = 1
		while wanted[at] do
			local grammar = wanted[at].grammar
			for _, name in ipairs(grammar and grammar.within or {}) do
				local inner = languages.called(all, name)
				if inner and not taken[inner.name] then taken[inner.name], wanted[#wanted + 1] = true, inner end
			end
			at = at + 1
		end
		local lines, queries, titles = {}, {}, {}
		--: is(lines, List(String)); is(queries, List(String)); is(titles, List(String))
		for _, one in ipairs(wanted) do
			local grammar = one.grammar
			if grammar then
				local parts = {} --: is(parts, List(String))
				for _, path in ipairs(grammar.queries) do
					local text, why = o.files.read_file(path)
					if text then parts[#parts + 1] = text else o.log(why or path) end
				end
				local inner_path = grammar.inner
				local inner, marks = inner_path and o.files.read_file(inner_path) or "", table.concat(parts, "\n")
				titles[#titles + 1] = one.label
				for _, line in ipairs({ grammar.file, grammar.symbol, grammar.is_shipped and "1" or "0", grammar.first_wins and "1" or "0", " " .. one.name .. " " .. table.concat(one.also, " "):lower() .. " ", tostring(#marks), tostring(#inner) }) do
					lines[#lines + 1] = (line:gsub("\n", " "))
				end
				queries[#queries + 1] = marks .. inner
			end
		end
		local head = table.concat(lines, "\n") .. "\n"
		return o.files.in_memory("languages", ("%d %d\n"):format(#titles, #head) .. head .. table.concat(queries)), titles
	end
	--: is_function(file_of, { languages.Language }, { Optional(on_disk.File), List(String) })

	local function open(name, text)
		--: is(name, String); is(text, String)
		local language = languages.called(o.languages(), name)
		if not language or not language.grammar or #text > LONGEST then return nil end
		local film, titles = file_of(language)
		local count = #titles
		if not film then return nil end
		local process, why = o.start({ directory = o.root .. "/lua/", module = "writing/tree_colors_work", libraries = { "colors" }, film = film, limits = LIMITS, start_ms = START_MS })
		if not process then
			film:close()
			o.log("no colors: " .. (why or ""))
			return nil
		end
		local names, edits, asked, is_busy, is_closed = {}, {}, nil, true, false
		--: is(names, Map(Number, List(String))); is(edits, List(colorers.Edit)); is(asked, Optional(Asked))
		local go_on

		local function stop(trouble)
			--: is(trouble, Optional(String))
			if is_closed then return end
			is_closed = true
			process:close()
			film:close()
			if trouble then o.log("no colors: " .. trouble) end
		end
		--: is_function(stop, { Optional(String) }, {})
		-- Into the file that both sides have. It reads nothing there while it isn't asked anything.
		local function write(bytes)
			--: is(bytes, String)
			return film:seek(0) and film:write(o.memory.view(bytes)) or false
		end
		--: is_function(write, { String }, { Boolean })
		-- Whoever has taken the process over can say anything, so all of it is looked at.
		local function read_marks(found, from, to)
			--: is(found, Number); is(from, Number); is(to, Number)
			if found < 0 or found > MOST then return nil end
			local room, marks, at = o.memory.UInt32s(math.max(1, found * 3)), {}, from
			--: is(marks, List(colorers.Mark))
			if found > 0 and not process:read(0, room:bytes()) then return nil end
			for i = 0, found - 1 do
				local a, b, id = room:get(i * 3), room:get(i * 3 + 1), room:get(i * 3 + 2)
				local list = names[math.floor(id / 65536)]
				local called = list and list[id % 65536 + 1]
				if a < at or b <= a or b > to or not called then return nil end
				marks[#marks + 1], at = { from_byte = a, to_byte = b, name = called }, b
			end
			return marks
		end
		--: is_function(read_marks, { Number, Number, Number }, { Optional(List(colorers.Mark)) })

		function go_on()
			local now = asked
			if is_busy or is_closed or not now or not now.is_new and #edits == 0 then return end
			local parts, added, size = {}, {}, 0
			--: is(parts, List(String)); is(added, List(String))
			for i, edit in ipairs(edits) do
				parts[i], added[i] = number_bytes(edit.at) .. number_bytes(edit.removed) .. number_bytes(#edit.added), edit.added
				size = size + 12 + #edit.added
			end
			local number = #edits
			if number > 0 and not write(table.concat(parts) .. table.concat(added)) then return stop("no room for what was typed") end
			local from, to = now.from_byte, now.to_byte
			edits, is_busy, now.is_new = {}, true, false
			process:ask({ number, size, from, to }, "find", STEP_MS, function(answer, trouble)
				is_busy = false
				if is_closed then return end
				if not answer then return stop(trouble) end
				local marks = read_marks(answer.numbers[1] or -1, from, to)
				if not marks then return stop("its process said something impossible") end
				local latest = asked
				-- They are of the text as it was when it was asked. The edits since then stay for the next time.
				if latest and not latest.is_new then latest.told(#edits > 0 and colorers.moved(marks, edits) or marks) end
				go_on()
			end)
		end
		--: is_function(go_on, {}, {})

		local function send_text()
			if not write(text) then return stop("no room for the text") end
			process:ask({ #text }, "text", math.ceil(TEXT_MS + #text * TEXT_MS_FOR_BYTE), function(done, trouble)
				text = ""
				if is_closed then return end
				if not done then return stop(trouble) end
				is_busy = false
				go_on()
			end)
		end
		--: is_function(send_text, {}, {})
		-- One after the other: each answer is written over the one before it.
		local ask_names
		function ask_names(i)
			--: is(i, Number)
			if i > count then return send_text() end
			process:ask({ i }, "names", STEP_MS, function(answer, trouble)
				if is_closed then return end
				if not answer then return stop(trouble) end
				local size, number = answer.numbers[1] or -1, answer.numbers[2] or 0
				local called = titles[i] or ""
				if size < 0 then o.log("no colors for " .. called .. ": its grammar can't be used here") end
				for j, what in ipairs({ "the colors", "the parts in other languages" }) do
					local mistake = answer.numbers[j + 2] or 0
					if mistake > 0 then o.log(("the query for %s of %s isn't used: at byte %d there is a mistake"):format(what, called, mistake)) end
				end
				if size >= 0 and size < 65536 then
					local room, list = o.memory.Bytes(math.max(1, size)), {}
					--: is(list, List(String))
					if process:read(0, room) then
						for one in room:text(0, size):gmatch("([^%z]*)%z") do list[#list + 1] = one end
						names[number] = list
					end
				end
				ask_names(i + 1)
			end)
		end
		--: is_function(ask_names, { Number }, {})
		ask_names(1)
		return {
			change = function(new)
				--: is(new, List(colorers.Edit))
				if is_closed then return end
				local now = asked
				for _, edit in ipairs(new) do
					edits[#edits + 1] = edit
					local by = #edit.added - edit.removed
					if now and now.from_byte > edit.at then now.from_byte = math.max(edit.at, now.from_byte + by) end
					if now and now.to_byte >= edit.at then now.to_byte = math.max(edit.at, now.to_byte + by) end
				end
				go_on()
			end,
			ask = function(from, to, told)
				--: is(from, Number); is(to, Number); is(told, colorers.Told)
				asked = { from_byte = from, to_byte = to, told = told, is_new = true }
				go_on()
			end,
			close = function() stop(nil) end,
		}
	end
	--: is_function(open, { String, String }, { Optional(colorers.Colored) })
	return { open = open }
end
