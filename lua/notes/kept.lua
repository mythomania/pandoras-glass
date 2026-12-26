-- A Notebook made of a Keeping, which is where the notes are, and a Notation, which is how they're written (notes.keeping). What all notebooks have in common is here:
-- what links here, changes of several notes at once, links that stay whole, undoing, and hearing of what others change.
--
--   kept({ tools, name, keeping, notation, unfinished }) -> a notebook.Notebook
--     unfinished: an Unfinished, or nil: then a change of several notes can stay half done if the program ends in the middle of it. For a Keeping with write_all it's never needed
--   Unfinished: a text that outlives the program, in a place of its own for each notebook: read(told): "" if there is none. write(text, told)
--
-- Notes are read once, and again if whoever keeps them says that there is another version. So everything is asked for by listing all of them, but while somebody follows the notebook: then it's as it was
-- until something else is heard, and then only what was heard of is asked for, if the Keeping can say which one it is.
--
-- What it costs: every note is read and parsed when the notebook is first asked, on the thread that asks, and all of it is kept: the text, the parsed document, links and tasks. Measured with
-- notes of 4 KB: 1,000 take 3.5 s and 0.5 GB, 10,000 over 20 s and 2 GB, about 50 times their size. `find` lists the folder, puts the links of all notes together and makes the plain text of each, every time.
-- That is what links, renaming and undoing need of a notebook. Whoever only wants to find notes asks the files instead (everything.note_files).
local days = require("times.days")
local html = require("documents.html")
local documents = require("documents.document")
local joining = require("documents.joining")
local keepings = require("notes.keeping")
local changes = require("finding.changes")
local distinct_keys = require("finding.keys")
local notebooks = require("notes.notebook")
local plain = require("things.plain")
local property = require("finding.property")
local results = require("results")
local source = require("documents.source")
local sources = require("finding.sources")
local tasks = require("tasks.task")

--: local Running = results.Running
--: local Nothing = results.Nothing
--: local Head = keepings.Head
--: local Index = keepings.Index
--: local Write = keepings.Write
--: local Note = notebooks.Note
--: local Page = notebooks.Page
--: Unfinished = { read = Function({ results.Told(String) }, { Running }), write = Function({ String, results.Told(Nothing) }, { Running }) }
--: Options = { tools = results.Tools, name = String, keeping = keepings.Keeping, notation = keepings.Notation, unfinished = Optional(Unfinished) }
-- Who a note is stays the same when it gets another key here.
--: Told = { who = String, key = String, content = String }
--: Seen = { version = String, head = Optional(Head) }
-- was: nil for a new one. renamed: what links have to call a block now, by its number among those with a text. is_goal: an edit is about it
--: Item = { was = Optional(Head), key = Optional(String), content = String, read = keepings.Read, is_gone = Boolean, is_goal = Boolean, renamed = Map(Number, String) }

-- How links call a note that has no key yet: this and 12 digits, so that it looks like an id. No id that is made at random begins so.
local NAMELESS = "f00dfeedc0de4a11bead"
local function is_nameless(key)
	--: is(key, Optional(String))
	return key ~= nil and key:sub(1, #NAMELESS) == NAMELESS
end
--: is_function(is_nameless, { Optional(String) }, { Boolean })
-- The text that was number `at` when it was told, or else the only one that says the same, as a name for a block can be a text in front of it. Up to to_byte it has to be the same; what is behind that may have links by now.
local function text_there(read, at, text, to_byte)
	--: is(read, keepings.Read); is(at, Number); is(text, String); is(to_byte, Number)
	local found, count, start = nil, 0, text:sub(1, to_byte)
	--: is(found, Optional(documents.TextBlock))
	for i, one in ipairs(documents.texts(read.document.blocks)) do
		if one.text:sub(1, to_byte) == start then
			if i == at then return one end
			found, count = one, count + 1
		end
	end
	return count == 1 and found or nil
end
--: is_function(text_there, { keepings.Read, Number, String, Number }, { Optional(documents.TextBlock) })

local CHANGED, GONE = "it has changed since it was loaded", "it no longer exists"
-- So often something is written down again if somebody else has just written there.
local TIMES = 4

-- The block that is in `now` where `wanted` is in `before`: both were read from the same content.
local function twin(before, now, wanted)
	--: is(before, List(documents.Block)); is(now, List(documents.Block)); is(wanted, documents.Block)
	for i, block in ipairs(before) do
		local other = now[i]
		if not other then return nil end
		if block == wanted then return other end
		local go = twin
		local found = go(documents.inner(block), documents.inner(other), wanted)
		if found then return found end
	end
	return nil
end
--: is_function(twin, { List(documents.Block), List(documents.Block), documents.Block }, { Optional(documents.Block) })

local function by_place(a, b)
	--: is(a, source.Edit); is(b, source.Edit)
	return a.from_source < b.from_source
end
--: is_function(by_place, { source.Edit, source.Edit }, { Boolean })
-- edits: of one text, none in another.
local function edited(text, edits)
	--: is(text, String); is(edits, List(source.Edit))
	table.sort(edits, by_place)
	local out, at = {}, 0
	--: is(out, List(String))
	for _, one in ipairs(edits) do
		out[#out + 1] = text:sub(at + 1, one.from_source)
		out[#out + 1] = one.text
		at = one.to_source
	end
	out[#out + 1] = text:sub(at + 1)
	return table.concat(out)
end
--: is_function(edited, { String, List(source.Edit) }, { String })

local function same_meaning(a, b)
	--: is(a, keepings.Meaning); is(b, keepings.Meaning)
	if a.is == "note" and b.is == "note" then return a.key == b.key and a.part == b.part end
	if a.is == "file" and b.is == "file" then return a.key == b.key end
	if a.is == "address" and b.is == "address" then return a.address == b.address end
	return a.is == b.is
end
--: is_function(same_meaning, { keepings.Meaning, keepings.Meaning }, { Boolean })

-- As a new change that takes these back.
local function reversed(writes, wrote)
	--: is(writes, List(Write)); is(wrote, List(keepings.Wrote))
	local all = {}
	--: is(all, List(Write))
	for i = #writes, 1, -1 do
		local one, now = writes[i], wrote[i]
		if one and now then
			local key = now.key
			local own = { key = key ~= "" and key or one.key, before = one.after and (now.content or one.after), after = one.before, new_key = nil } --: is(own, Write)
			if one.before and one.after and one.key ~= key then own.new_key = one.key end
			all[#all + 1] = own
		end
	end
	return all
end
--: is_function(reversed, { List(Write), List(keepings.Wrote) }, { List(Write) })

local function written(writes)
	--: is(writes, List(Write))
	local all = {}
	--: is(all, Map(OneOf(String, Number), plain.Value))
	for i, one in ipairs(writes) do
		local own = {}
		--: is(own, Map(OneOf(String, Number), plain.Value))
		local key, before, after, new_key = one.key, one.before, one.after, one.new_key
		if key then own.key = key end
		if before then own.before = before end
		if after then own.after = after end
		if new_key then own.new_key = new_key end
		all[i] = own
	end
	return plain.write(all)
end
--: is_function(written, { List(Write) }, { String })
local function read_writes(text)
	--: is(text, String)
	local value, all = plain.read(text), {}
	--: is(all, List(Write))
	if type(value) ~= "table" then return nil end
	local function text_of(own)
		--: is(own, Optional(plain.Value))
		return type(own) == "string" and own or nil
	end
	--: is_function(text_of, { Optional(plain.Value) }, { Optional(String) })
	local at = 1
	while true do
		local own = value[at]
		if type(own) ~= "table" then return all end
		all[at] = { key = text_of(own.key), before = text_of(own.before), after = text_of(own.after), new_key = text_of(own.new_key) }
		at = at + 1
	end
end
--: is_function(read_writes, { String }, { Optional(List(Write)) })

return function(options)
	--: is(options, Options)
	local tools, keeping, notation, unfinished = options.tools, options.keeping, options.notation, options.unfinished
	local seen, whos, keys, count = {}, {}, {}, 0
	--: is(seen, Map(String, Seen)); is(whos, Map(String, String)); is(keys, Map(String, String))
	-- By what has functions, as only that is still itself behind a wrapper: a Page is known by its note, and a NewNote by its blocks.
	local notes_told, files_told = weak_map(), weak_map()
	--: is(notes_told, Map(Note, Told)); is(files_told, Map(notebooks.AttachedFile, String))
	local is_whole = unfinished == nil
	-- How many follow, how often something was heard or written, and what there is, if somebody hears what changes. to_look_at: all in it that may be another by now, and when that was heard.
	local count_following, count_heard, current, to_look_at = 0, 0, nil, {}
	--: is(current, Optional(Index)); is(to_look_at, Map(String, Number))
	-- key: nil: it can be any.
	local function heard_something(key)
		--: is(key, Optional(String))
		count_heard = count_heard + 1
		if key and current and keeping.find_one then to_look_at[key] = count_heard else current, to_look_at = nil, {} end
	end
	--: is_function(heard_something, { Optional(String) }, {})
	local readers = {}
	--: is(readers, Map(String, Function({ results.Told(String) }, { Running })))
	local names_of_files = {}
	--: is(names_of_files, Map(String, String))

	local function who_of(key)
		--: is(key, String)
		local known = whos[key]
		if known then return known end
		count = count + 1
		local who = tostring(count)
		whos[key], keys[who] = who, key
		return who
	end
	--: is_function(who_of, { String }, { String })
	local function moved(key, new_key)
		--: is(key, String); is(new_key, String)
		if key == new_key then return end
		local who = who_of(key)
		whos[key], whos[new_key], keys[who] = nil, who, new_key
	end
	local function later(told, result) return results.later(tools, told, result) end
	--: is_function(later, { results.Told(T), results.Result(T) }, { Running })

	-- One after the other, or in one step where that's possible. What was done is taken back if one fails: fail, then. next_(wrote)
	local function write_all(steps, writes, fail_with, go_on_with)
		--: is(steps, results.Steps); is(writes, List(Write)); is(fail_with, Function({ results.Trouble }, {})); is(go_on_with, Function({ List(keepings.Wrote) }, {}))
		local at_once = keeping.write_all
		local function heard_of(wrote)
			--: is(wrote, List(keepings.Wrote))
			for _, one in ipairs(writes) do for _, key in ipairs({ one.key or "", one.new_key or "" }) do if key ~= "" then heard_something(key) end end end
			for _, one in ipairs(wrote) do if one.key ~= "" then heard_something(one.key) end end
		end
		heard_of({})
		local function next_(done)
			--: is(done, List(keepings.Wrote))
			heard_of(done)
			go_on_with(done)
		end
		local function fail(trouble)
			--: is(trouble, results.Trouble)
			heard_something(nil)
			fail_with(trouble)
		end
		--: is_function(fail, { results.Trouble }, {})
		if at_once and #writes > 0 then
			return steps.now(at_once(writes, function(done) if done.is == "done" then next_(done.value) else fail(done) end end))
		end
		local done, at = {}, 0
		--: is(done, List(keepings.Wrote))
		local function clear(after)
			--: is(after, Function({}, {}))
			if not unfinished or #writes < 2 then return after() end
			-- What is left there is about notes that aren't as it says any more, so it does no harm.
			unfinished.write("", function() after() end)
		end
		--: is_function(clear, { Function({}, {}) }, {})
		local function take_back(trouble)
			--: is(trouble, results.Trouble)
			local left, number = {}, 0
			--: is(left, List(Write))
			local first = {}
			--: is(first, List(Write))
			for i = 1, #done do first[i] = writes[i] end
			left = reversed(first, done)
			local stays = {}
			--: is(stays, List(String))
			local function go_on()
				number = number + 1
				local one = left[number]
				if one then
					keeping.write(one, function(result)
						if result.is == "done" then return go_on() end
						stays[#stays + 1] = (one.key or "") .. ": " .. results.why(result)
						go_on()
					end)
				elseif #stays > 0 then fail({ is = "unclear", why = results.why(trouble) .. ". The changes made before that couldn't be undone: " .. table.concat(stays, "; ") })
				elseif trouble.is == "unclear" then fail(trouble)
				else clear(function() fail(trouble) end) end
			end
			--: is_function(go_on, {}, {})
			go_on()
		end
		--: is_function(take_back, { results.Trouble }, {})
		local function go_on()
			at = at + 1
			local one = writes[at]
			if not one then return clear(function() next_(done) end) end
			if steps.is_stopped() then return take_back({ is = "stopped" }) end
			steps.now(keeping.write(one, function(result)
				if result.is ~= "done" then return take_back(result) end
				done[at] = result.value
				go_on()
			end))
		end
		--: is_function(go_on, {}, {})
		if not unfinished or #writes < 2 then return go_on() end
		steps.now(unfinished.write(written(writes), function(result) if result.is == "done" then go_on() else fail(result) end end))
	end
	--: is_function(write_all, { results.Steps, List(Write), Function({ results.Trouble }, {}), Function({ List(keepings.Wrote) }, {}) }, {})

	-- What a program that ended in the middle has left is taken back, but for what somebody has changed since.
	local function make_whole(steps, fail, next_)
		--: is(steps, results.Steps); is(fail, Function({ results.Trouble }, {})); is(next_, Function({}, {}))
		if is_whole or not unfinished then return next_() end
		local own = unfinished
		steps.now(own.read(function(text)
			if text.is ~= "done" then return fail(text) end
			local writes = text.value ~= "" and read_writes(text.value) or nil
			if not writes then
				is_whole = true
				return next_()
			end
			local after = {}
			--: is(after, List(keepings.Wrote))
			for i, one in ipairs(writes) do after[i] = keepings.wrote(one.after and (one.new_key or one.key or "") or "") end
			local left, at = reversed(writes, after), 0
			local function go_on()
				at = at + 1
				local one = left[at]
				if one then
					-- It fails for all that wasn't changed yet, or is another by now.
					steps.now(keeping.write(one, function(result)
						if result.is == "not now" or result.is == "stopped" or result.is == "unclear" then return fail(result) end
						go_on()
					end))
				else
					steps.now(own.write("", function(cleared)
						if cleared.is ~= "done" then return fail(cleared) end
						is_whole = true
						next_()
					end))
				end
			end
			--: is_function(go_on, {}, {})
			go_on()
		end))
	end
	--: is_function(make_whole, { results.Steps, Function({ results.Trouble }, {}), Function({}, {}) }, {})

	-- All that is there now.
	-- next_(what it is now, or nil: it's gone since it was listed)
	local function look_at(steps, one, fail, next_)
		--: is(steps, results.Steps); is(one, keepings.Listed); is(fail, Function({ results.Trouble }, {})); is(next_, Function({ Optional(Seen) }, {}))
		local key, known = one.key, seen[one.key]
		steps.now(one.read(function(content)
			if content.is == "failed" then return next_(nil) end
			if content.is ~= "done" then return fail(content) end
			local head = known and known.head
			if not head or head.content ~= content.value then
				local read = notation.read(key, content.value)
				head = nil
				if read then
					local own = { key = key, content = content.value, read = read } --: is(own, Head)
					head = own
				end
			end
			next_({ version = one.version, head = head })
		end))
	end
	--: is_function(look_at, { results.Steps, keepings.Listed, Function({ results.Trouble }, {}), Function({ Optional(Seen) }, {}) }, {})

	-- What there is, with this one as it is now: a note, a file that isn't one, or neither.
	local function put_instead(key, head, is_file)
		--: is(key, String); is(head, Optional(Head)); is(is_file, Boolean)
		local index = current
		if not index then return end
		local was = index.by_key[key]
		if was and head then
			if was == head then return end
			local new = keepings.instead(notation, index, was, head)
			if new then
				current = new
				return
			end
		elseif not was and not head and is_file == (index.files[key] == true) then return end
		local heads, files = {}, {}
		--: is(heads, List(Head)); is(files, List(String))
		for _, one in ipairs(index.heads) do if one.key ~= key then heads[#heads + 1] = one end end
		if head then heads[#heads + 1] = head end
		table.sort(heads, function(a, b) return a.key < b.key end)
		for one in pairs(index.files) do if one ~= key then files[#files + 1] = one end end
		if is_file then files[#files + 1] = key end
		table.sort(files)
		current = keepings.index(notation, heads, files)
	end
	--: is_function(put_instead, { String, Optional(Head), Boolean }, {})

	local function load(steps, fail, next_)
		--: is(steps, results.Steps); is(fail, Function({ results.Trouble }, {})); is(next_, Function({ Index }, {}))
		local known_index, before, find_one = current, count_heard, keeping.find_one
		local key, heard_at = next(to_look_at)
		if known_index and not key then return steps.now(later(function() next_(known_index) end, results.nothing)) end
		if known_index and key and find_one then
			local again = load
			local function lose(trouble)
				--: is(trouble, results.Trouble)
				heard_something(nil)
				fail(trouble)
			end
			local function over(head, is_file)
				--: is(head, Optional(Head)); is(is_file, Boolean)
				-- Else somebody else has done it, or it's another again.
				if to_look_at[key] == heard_at then
					to_look_at[key] = nil
					put_instead(key, head, is_file)
				end
				again(steps, fail, next_)
			end
			--: is_function(over, { Optional(Head), Boolean }, {})
			return steps.now(find_one(key, function(found)
				if found.is ~= "done" then return lose(found) end
				local one, known = found.value, seen[key]
				readers[key], names_of_files[key] = one and one.read or nil, one and one.name or nil
				if not one then
					seen[key] = nil
					return over(nil, false)
				end
				if not one.is_note then return over(nil, true) end
				if known and known.version == one.version and one.version ~= "" then return over(known.head, known.head == nil) end
				look_at(steps, one, lose, function(own)
					seen[key] = own
					over(own and own.head, own ~= nil and own.head == nil)
				end)
			end))
		end
		make_whole(steps, fail, function()
			steps.now(keeping.list(function(listed)
				if listed.is ~= "done" then return fail(listed) end
				local all, at, files, heads, now = listed.value, 0, {}, {}, {}
				--: is(files, List(String)); is(heads, List(Head)); is(now, Map(String, Seen))
				readers, names_of_files = {}, {}
				table.sort(all, function(a, b) return a.key < b.key end)
				local function take(key, own)
					--: is(key, String); is(own, Seen)
					now[key] = own
					local head = own.head
					if head then heads[#heads + 1] = head else files[#files + 1] = key end
				end
				local function go_on()
					while true do
						at = at + 1
						local one = all[at]
						if not one then break end
						local key, known = one.key, seen[one.key]
						readers[key], names_of_files[key] = one.read, one.name
						if not one.is_note then files[#files + 1] = key
						elseif known and known.version == one.version and one.version ~= "" then take(key, known)
						else
							if steps.is_stopped() then return fail({ is = "stopped" }) end
							return look_at(steps, one, fail, function(own)
								if own then take(key, own) end
								go_on()
							end)
						end
					end
					seen = now
					local index = keepings.index(notation, heads, files)
					if count_following > 0 and before == count_heard then current, to_look_at = index, {} end
					next_(index)
				end
				--: is_function(go_on, {}, {})
				go_on()
			end))
		end)
	end
	--: is_function(load, { results.Steps, Function({ results.Trouble }, {}), Function({ Index }, {}) }, {})

	local make_page

	local function make_note(head)
		--: is(head, Head)
		local who, read = who_of(head.key), head.read
		-- As it is now, wherever that is.
		local function find(steps, told, next_)
			--: is(steps, results.Steps); is(told, Function({ results.Trouble }, {})); is(next_, Function({ Index, Head }, {}))
			load(steps, told, function(index)
				local now = index.by_key[keys[who] or ""]
				if not now then return told(results.failed(GONE)) end
				next_(index, now)
			end)
		end
		--: is_function(find, { results.Steps, Function({ results.Trouble }, {}), Function({ Index, Head }, {}) }, {})
		local own = { key = head.key, title = read.title, properties = read.properties, day = read.day, read = function(told)
			local steps = results.steps()
			find(steps, told, function(index, now) told(results.done(make_page(index, now))) end)
			return steps.running
		end, list_links_here = function(told)
			--: is(told, results.Told(List(notebooks.Reference)))
			local steps = results.steps()
			find(steps, told, function(index, now)
				local all = {}
				--: is(all, List(notebooks.Reference))
				local page, last = nil, nil
				--: is(page, Optional(Page)); is(last, Optional(Head))
				for _, one in ipairs(keepings.leading_to(notation, index, now.key)) do
					local own = one.head == last and page or make_page(index, one.head)
					page, last = own, one.head
					local there = own.links[one.number]
					if there then all[#all + 1] = { page = own, link = there } end
				end
				told(results.done(all))
			end)
			return steps.running
		end } --: is(own, Note)
		notes_told[own] = { who = who, key = head.key, content = head.content }
		return own
	end
	--: is_function(make_note, { Head }, { Note })

	local function make_file(key)
		--: is(key, String)
		local own = { name = names_of_files[key] or key:match("[^/]*$") or key, is_same_as = function(other) return files_told[other] == key end, read = function(told)
			local steps = results.steps()
			load(steps, told, function()
				local read = readers[key]
				if not read then return told(results.failed(GONE)) end
				steps.now(read(told))
			end)
			return steps.running
		end } --: is(own, notebooks.AttachedFile)
		files_told[own] = key
		return own
	end
	--: is_function(make_file, { String }, { notebooks.AttachedFile })

	-- Writes these, and then looks again: next_(Index, keys). undo is what takes it back.
	local function perform(steps, writes, fail, next_)
		--: is(steps, results.Steps); is(writes, List(Write)); is(fail, Function({ results.Trouble }, {})); is(next_, Function({ Index, List(keepings.Wrote) }, {}))
		write_all(steps, writes, fail, function(done)
			for i, one in ipairs(writes) do
				local key, now = one.key, done[i]
				if one.before and key and now and now.key ~= "" then moved(key, now.key) end
			end
			-- It's there, whatever becomes of looking at it.
			load(steps, function(trouble) fail({ is = "unclear", why = "it was written, but then an error occurred: " .. results.why(trouble) }) end, function(index) next_(index, done) end)
		end)
	end
	--: is_function(perform, { results.Steps, List(Write), Function({ results.Trouble }, {}), Function({ Index, List(keepings.Wrote) }, {}) }, {})

	-- The same, where notes that got their key only by that are linked: with that key, as a second change. `done` is then what came of both.
	local function perform_named(steps, writes, items, of, fail, next_)
		--: is(steps, results.Steps); is(writes, List(Write)); is(items, List(Item)); is(of, Map(Item, Number)); is(fail, Function({ results.Trouble }, {})); is(next_, Function({ Index, List(keepings.Wrote) }, {}))
		perform(steps, writes, fail, function(index, done)
			local real, more, whose = {}, {}, {}
			--: is(real, Map(String, String)); is(more, List(Write)); is(whose, List(Number))
			for _, item in ipairs(items) do
				local own = done[of[item] or 0]
				if own and is_nameless(item.key) then real[item.key or ""] = own.key end
			end
			for i, one in ipairs(writes) do
				local own, after = done[i], one.after
				if own and after and after:find(NAMELESS, 1, true) then
					local now = own.content or after
					local named = now:gsub("f00dfeedc0de4a11bead%x%x%x%x%x%x%x%x%x%x%x%x", real)
					if named ~= now then more[#more + 1], whose[#whose + 1] = { key = own.key, before = now, after = named, new_key = nil }, i end
				end
			end
			if #more == 0 then return next_(index, done) end
			perform(steps, more, function(trouble)
				write_all(steps, reversed(writes, done), function(other) fail({ is = "unclear", why = "the notes were saved, but not the links between them: " .. results.why(trouble) .. "; " .. results.why(other) }) end, function() fail(trouble) end)
			end, function(last, wrote)
				for i, number in ipairs(whose) do
					local own, change = wrote[i], more[i]
					if own and change then done[number] = { key = own.key, content = own.content or change.after } end
				end
				next_(last, done)
			end)
		end)
	end
	--: is_function(perform_named, { results.Steps, List(Write), List(Item), Map(Item, Number), Function({ results.Trouble }, {}), Function({ Index, List(keepings.Wrote) }, {}) }, {})

	local function undoing(writes, done)
		--: is(writes, List(Write)); is(done, List(keepings.Wrote))
		return function(told)
			--: is(told, results.Told(Nothing))
			local steps, back = results.steps(), reversed(writes, done)
			load(steps, told, function(index)
				for _, one in ipairs(back) do
					local now = index.by_key[one.key or ""]
					if (now and now.content or nil) ~= one.before then return told(results.failed((one.key or "a note") .. ": " .. CHANGED)) end
				end
				perform(steps, back, told, function() told(results.nothing) end)
			end)
			return steps.running
		end
	end
	--: is_function(undoing, { List(Write), List(keepings.Wrote) }, { Function({ results.Told(Nothing) }, { Running }) })

	local function do_task(key_then, content_then, task, doing, told)
		--: is(key_then, String); is(content_then, String); is(task, keepings.RawTask); is(doing, keepings.Doing); is(told, results.Told(tasks.Task))
		local steps, who, line = results.steps(), who_of(key_then), content_then:sub(task.from_source + 1, task.to_source)
		load(steps, told, function(index)
			local head = index.by_key[keys[who] or ""]
			if not head then return told(results.failed(GONE)) end
			local found, number, times = nil, 0, 0
			--: is(found, Optional(keepings.RawTask))
			-- Something else in the note can have changed.
			for i, one in ipairs(head.read.tasks) do
				if head.content:sub(one.from_source + 1, one.to_source) == line then
					times = times + 1
					if times == 1 or head.content == content_then and one.from_source == task.from_source then found, number = one, i end
				end
			end
			if not found or times > 1 and head.content ~= content_then then return told(results.failed(CHANGED)) end
			local content, why = notation.do_task(head.content, found, doing)
			local again = content and notation.read(head.key, content)
			if not content or not again then return told(results.failed(why or "it can't be done here")) end
			if doing.is == "remove" and #again.tasks >= #head.read.tasks or doing.is ~= "remove" and #again.tasks ~= #head.read.tasks then return told(results.failed("it would have a different meaning here")) end
			perform(steps, { { key = head.key, before = head.content, after = content } }, told, function(now)
				local there = now.by_key[head.key]
				local page = there and make_page(now, there)
				local own = page and page.tasks[math.min(number, #page.tasks)]
				local gone = { key = "", title = task.title, notes = "", labels = task.labels, is_done = task.is_done, comes_back = false, parts = {} } --: is(gone, tasks.Task)
				if doing.is == "remove" then told(results.done(gone))
				elseif own then told(results.done(own.task))
				else told({ is = "unclear", why = CHANGED }) end
			end)
		end)
		return steps.running
	end
	--: is_function(do_task, { String, String, keepings.RawTask, keepings.Doing, results.Told(tasks.Task) }, { Running })

	-- key: which of the note's
	local function make_task(head, raw, key)
		--: is(head, Head); is(raw, keepings.RawTask); is(key, String)
		local function doing(what)
			--: is(what, keepings.Doing)
			return function(told) return do_task(head.key, head.content, raw, what, told) end
		end
		--: is_function(doing, { keepings.Doing }, { Function({ results.Told(tasks.Task) }, { Running }) })
		return { key = key .. " " .. head.key, title = raw.title, notes = "", due = raw.due, priority = raw.priority, labels = raw.labels, is_done = raw.is_done, done_at_unix_seconds = raw.done_at_unix_seconds, comes_back = raw.comes_back, parts = {},
			finish = raw.can_finish and doing({ is = "finish" }) or nil, reopen = doing({ is = "reopen" }), change = function(changes, told) return doing({ is = "change", changes = changes })(told) end, remove = function(told)
				--: is(told, results.Told(Nothing))
				return doing({ is = "remove" })(function(result) if result.is == "done" then told(results.nothing) else told(result) end end)
			end }
	end
	--: is_function(make_task, { Head, keepings.RawTask, String }, { tasks.Task })

	make_page = function(index, head)
		--: is(index, Index); is(head, Head)
		local note, read, links, all = make_note(head), head.read, {}, {}
		--: is(links, List(notebooks.Link)); is(all, List(notebooks.TaskThere))
		for i, link in ipairs(read.links) do
			local meaning = notation.meaning(index, head.key, link.address)
			local to = nil
			--: is(to, Optional(notebooks.Target))
			if meaning.is == "note" then
				local who, part = who_of(meaning.key), meaning.part
				to = { is = "note", part = part, open = function(told)
					--: is(told, results.Told(notebooks.Spot))
					local steps = results.steps()
					load(steps, told, function(now)
						local there = now.by_key[keys[who] or ""]
						if not there then return told(results.failed(GONE)) end
						local page = make_page(now, there)
						local block = part and notation.find_part(there.read, part) or nil
						local spot = { page = page, block = block, is_part_lost = part ~= nil and block == nil } --: is(spot, notebooks.Spot)
						told(results.done(spot))
					end)
					return steps.running
				end }
			elseif meaning.is == "file" then to = { is = "file", file = make_file(meaning.key) }
			elseif meaning.is == "address" then to = { is = "address", address = meaning.address }
			elseif meaning.is == "nothing yet" then to = { is = "nothing yet", title = meaning.title }
			else to = { is = "unknown", why = meaning.why } end
			links[i] = { block = link.block, from_byte = link.from_byte, to_byte = link.to_byte, property_name = link.property_name, is_embedded = link.is_embedded, to = to }
		end
		-- By the line that says it, so that it's another one once that changes.
		local distinct = distinct_keys.new()
		for i, raw in ipairs(read.tasks) do all[i] = { block = raw.block, task = make_task(head, raw, (distinct(distinct_keys.of_content({ raw.block and head.content:sub(raw.from_source + 1, raw.to_source) or "" })):gsub(" ", "-"))) } end
		local own = { note = note, document = read.document, links = links, sayings = read.sayings, tasks = all, board = read.board } --: is(own, Page)
		return own
	end
	--: is_function(make_page, { Index, Head }, { Page })

	-- foreseen: nil: it's done, and told says so. Otherwise it's only told what would be.
	local function change_or_foresee(edits, told, foreseen)
		--: is(edits, List(notebooks.Edit)); is(told, results.Told(notebooks.Changed)); is(foreseen, Optional(results.Told(notebooks.Foreseen)))
		local steps = results.steps()
		load(steps, told, function(before)
			local items, by_key, losses, made = {}, {}, {}, {}
			--: is(made, Map(List(documents.Block), Item))
			-- As index_now makes it, as long as no note has another name.
			local current = nil
			--: is(current, Optional(Index))
			--: is(items, List(Item)); is(by_key, Map(String, Item)); is(losses, List(results.Loss))
			local function lose(what, why, content) losses[#losses + 1] = { what = what, content = content, why = why } end
			--: is(lose, html.Lose)
			local function item_of(head)
				--: is(head, Head)
				local known = by_key[head.key]
				if known then return known end
				local own = { was = head, key = head.key, content = head.content, read = head.read, is_gone = false, is_goal = false, renamed = {} } --: is(own, Item)
				current = nil
				items[#items + 1], by_key[head.key] = own, own
				return own
			end
			--: is_function(item_of, { Head }, { Item })
			-- The one that this was told of, if it's still so.
			local function find(known, is_as_told)
				--: is(known, Optional(Told)); is(is_as_told, Boolean)
				if not known then return nil, "this isn't a note of this notebook" end
				local head = before.by_key[keys[known.who] or ""]
				if not head then return nil, GONE end
				if head.content ~= known.content then return nil, CHANGED end
				local own = item_of(head)
				if own.is_gone then return nil, "it's removed by another of these edits" end
				if is_as_told and own.content ~= known.content then return nil, "an earlier one of these edits changes the same note" end
				own.is_goal = true
				return own, nil
			end
			--: is_function(find, { Optional(Told), Boolean }, { Optional(Item), Optional(String) })
			local function put(item, placed, why)
				--: is(item, Item); is(placed, Optional(keepings.Placed)); is(why, Optional(String))
				if not placed then return why or "it can't be done here" end
				local read, trouble = notation.read(placed.key or item.key or "", placed.content)
				if not read then return trouble or "the result couldn't be read" end
				if current and table.concat(notation.names_of(item.key or "", item.read), "\0") ~= table.concat(notation.names_of(placed.key or item.key or "", read), "\0") then current = nil end
				item.key, item.content, item.read = placed.key or item.key, placed.content, read
				return nil
			end
			--: is_function(put, { Item, Optional(keepings.Placed), Optional(String) }, { Optional(String) })
			local function head_of(item)
				--: is(item, Item)
				return { key = item.key or "", content = item.content, read = item.read }
			end
			--: is_function(head_of, { Item }, { Head })
			local function index_now()
				if current then return current end
				local heads, files = {}, {}
				--: is(heads, List(Head)); is(files, List(String))
				for _, head in ipairs(before.heads) do if not by_key[head.key] then heads[#heads + 1] = head end end
				for _, item in ipairs(items) do if not item.is_gone then heads[#heads + 1] = head_of(item) end end
				for key in pairs(before.files) do files[#files + 1] = key end
				table.sort(files)
				local own = keepings.index(notation, heads, files)
				current = own
				return own
			end
			--: is_function(index_now, {}, { Index })

			-- blocks: as they were told, edit.block among them.
			local function put_link(item, blocks, edit)
				--: is(item, Item); is(blocks, List(documents.Block)); is(edit, notebooks.NewNoteLink)
				local read = item.read
				-- The block that the page was told with, in the content as it is.
				local number, block = nil, nil
				--: is(number, Optional(Number)); is(block, Optional(documents.TextBlock))
				for i, one in ipairs(documents.texts(blocks)) do if one == edit.block then number = i end end
				if number then block = text_there(read, number, edit.block.text, edit.to_byte) end
				local place = block and read.reading.texts[block]
				if not block or not place then return "an earlier one of these edits changes the same text" end
				local problem = documents.problem_of_span(block, edit.from_byte, edit.to_byte)
				if problem then return problem end
				local meaning, to = nil, edit.to
				--: is(meaning, Optional(keepings.Meaning))
				local named = ""
				if to.is == "note" or to.is == "new note" then
					local goal, trouble, goal_blocks, goal_content = nil, nil, {}, nil
					--: is(goal, Optional(Item)); is(trouble, Optional(String)); is(goal_blocks, List(documents.Block)); is(goal_content, Optional(String))
					if to.is == "note" then
						goal, trouble = find(notes_told[to.page.note], false)
						goal_blocks, goal_content = to.page.document.blocks, to.page.document.content
						if goal and goal ~= item then goal.is_goal = false end
					else goal, trouble, goal_blocks = made[to.note.blocks], "the note isn't in the same edits", to.note.blocks end
					if not goal then return trouble or GONE end
					local wanted, part = to.block, nil
					--: is(part, Optional(String))
					if wanted then
						-- The one that was told may have been read another time.
						local other, at, wanted_text = nil, 0, documents.text_block(wanted)
						--: is(other, Optional(documents.Block))
						if goal.content == goal_content then other = twin(goal_blocks, goal.read.document.blocks, wanted) end
						for i, one in ipairs(documents.texts(goal_blocks)) do if one == wanted_text then at = i end end
						if wanted_text then other = text_there(goal.read, at, wanted_text.text, #wanted_text.text) or other end
						if not other then return "an earlier one of these edits changes the same note" end
						local content, name, no = nil, nil, nil
						--: is(content, Optional(String)); is(name, Optional(String)); is(no, Optional(String))
						name, content, no = notation.name_part(goal.content, goal.read, other)
						if not name then return no or "links can't point there" end
						part = name
						if content and content ~= goal.content then
							local bad = put(goal, { key = goal.key, content = content }, nil)
							if bad then return bad end
							if goal == item then
								-- Its places are others now.
								read, block = goal.read, text_there(goal.read, number or 0, edit.block.text, edit.to_byte)
								place = block and read.reading.texts[block]
								if not block or not place then return "the link can't point there" end
							end
						end
					end
					meaning, named = { is = "note", key = goal.key or "", part = part }, goal.read.title
				elseif to.is == "file" then
					local key = files_told[to.file]
					if not key then return "this isn't a file of this notebook" end
					meaning, named = { is = "file", key = key }, to.file.name
				elseif to.is == "address" then meaning, named = { is = "address", address = to.address }, to.address
				else meaning, named = { is = "nothing yet", title = to.title }, to.title end
				local is_there = edit.from_byte < edit.to_byte
				local text = is_there and block.text:sub(edit.from_byte + 1, edit.to_byte) or named
				local index, key = index_now(), item.key or ""
				local link, no = notation.link(index, key, meaning, text, edit.is_embedded)
				if not link then return no or "such a link can't be written here" end
				local from, till = nil, nil
				--: is(from, Optional(Number)); is(till, Optional(Number))
				if is_there then
					local pieces = source.covered(place, edit.from_byte, edit.to_byte)
					local first, last = pieces[1], pieces[#pieces]
					if first and last then from, till = first.from_source, last.to_source end
				else
					from = source.where(place, edit.from_byte) or place.empty_at
					till = from
				end
				if not from or not till then return "nothing can be inserted there" end
				-- There "|" ends the cell.
				if place.kind == "cell" then link = link:gsub("\\?|", "\\|") end
				local count_before, text_before = #read.links, block.text
				local bad = put(item, { key = item.key, content = item.content:sub(1, from) .. link .. item.content:sub(till + 1) }, nil)
				if bad then return bad end
				if #item.read.links ~= count_before + 1 then return "it wouldn't be read as a link there" end
				for _, one in ipairs(item.read.links) do
					if one.from_source == from then
						if not same_meaning(notation.meaning(index, key, one.address), meaning) then return "it would point somewhere else" end
						local own = one.block
						if is_there and not edit.is_embedded and own and own.text ~= text_before then return "it would change the text there" end
						return nil
					end
				end
				return "it wouldn't be read as a link there"
			end
			--: is_function(put_link, { Item, List(documents.Block), notebooks.NewNoteLink }, { Optional(String) })
			local function new_link(edit)
				--: is(edit, notebooks.NewLink)
				local item, why = find(notes_told[edit.page.note], false)
				if not item then return why end
				local own = { block = edit.block, from_byte = edit.from_byte, to_byte = edit.to_byte, is_embedded = edit.is_embedded, to = edit.to } --: is(own, notebooks.NewNoteLink)
				return put_link(item, edit.page.document.blocks, own)
			end
			--: is_function(new_link, { notebooks.NewLink }, { Optional(String) })
			-- Once all of the new notes are there. The last one in a text comes first, so that the places of the others are as they were told.
			local function put_links_of(note, item)
				--: is(note, notebooks.NewNote); is(item, Item)
				local links = {}
				--: is(links, List(notebooks.NewNoteLink))
				for i, one in ipairs(note.links or {}) do links[i] = one end
				table.sort(links, function(a, b) return a.from_byte > b.from_byte end)
				for _, one in ipairs(links) do
					local to = one.to
					local goal = to.is == "new note" and made[to.note.blocks] or nil
					local kept_of = {}
					--: is(kept_of, List({ item = Item, content = String, read = keepings.Read }))
					kept_of[1] = { item = item, content = item.content, read = item.read }
					if goal and goal ~= item then kept_of[2] = { item = goal, content = goal.content, read = goal.read } end
					local why, text = put_link(item, note.blocks, one), one.block.text:sub(one.from_byte + 1, one.to_byte)
					local function back() for _, own in ipairs(kept_of) do own.item.content, own.item.read = own.content, own.read end end
					local to_note, is_to_part = goal and to.is == "new note" and to.note or nil, to.is == "new note" and to.block ~= nil
					if why and to_note and is_to_part then
						-- To the note, then, if not to that part of it.
						back()
						lose("the part that a link points to", why, text)
						why = put_link(item, note.blocks, { block = one.block, from_byte = one.from_byte, to_byte = one.to_byte, is_embedded = one.is_embedded, to = { is = "new note", note = to_note, block = nil } })
					end
					if why then
						back()
						lose("a link", why, text)
					end
				end
			end
			--: is_function(put_links_of, { notebooks.NewNote, Item }, {})

			local function apply(edit, next_)
				--: is(edit, notebooks.Edit); is(next_, Function({ Optional(String) }, {}))
				if edit.is == "new note" then
					local board = edit.board
					if board and (board.format ~= notation.board_format or #edit.blocks > 0 or edit.day) then return next_("there is no such board here") end
					local text = notation.write_blocks(edit.blocks, lose)
					local placed, why = notation.add(index_now(), { title = edit.title, day = edit.day, text = text, properties = edit.properties, board = board and board.content })
					local read = placed and notation.read(placed.key or "", placed.content)
					if not placed or not read then return next_(why or "it can't be written here") end
					-- Until it has one that it's found by, links have this instead.
					local key = placed.key or NAMELESS .. ("%012x"):format(#items + 1)
					local own = { was = nil, key = key, content = placed.content, read = read, is_gone = false, is_goal = true, renamed = {} } --: is(own, Item)
					items[#items + 1], made[edit.blocks] = own, own
					if not current then index_now() else keepings.put_in(notation, current, head_of(own)) end
					return next_(nil)
				elseif edit.is == "new content" then
					local known = notes_told[edit.page.note]
					local head = known and before.by_key[keys[known.who] or ""]
					if edit.joins and known and head and head.content ~= known.content and not by_key[head.key] then
						local both, conflicts = joining.join(known.content, edit.document.content, head.content)
						local first = conflicts[1]
						if not both then return next_("the same text was also changed elsewhere: " .. (first and (first.theirs ~= "" and first.theirs or first.was) or "")) end
						local own = item_of(head)
						own.is_goal = true
						return next_(put(own, { key = own.key, content = both }, nil))
					end
					local item, why = find(known, true)
					if not item then return next_(why) end
					return next_(put(item, { key = item.key, content = edit.document.content }, nil))
				elseif edit.is == "new board" then
					local item, why = find(notes_told[edit.page.note], true)
					if not item then return next_(why) end
					local there = item.read.board
					if not there or there.format ~= edit.board.format then return next_("this note isn't such a board") end
					return next_(put(item, { key = item.key, content = edit.board.content }, nil))
				elseif edit.is == "new title" then
					local item, why = find(notes_told[edit.note], false)
					if not item then return next_(why) end
					return next_(put(item, notation.retitle(index_now(), head_of(item), edit.title)))
				elseif edit.is == "new properties" then
					local item, why = find(notes_told[edit.note], false)
					if not item then return next_(why) end
					return next_(put(item, notation.set(index_now(), head_of(item), edit.taken, edit.put)))
				elseif edit.is == "removal" then
					local item, why = find(notes_told[edit.note], false)
					if item then item.is_gone, current = true, nil end
					return next_(why)
				elseif edit.is == "new link" then return next_(new_link(edit))
				elseif edit.is == "new sayings" then
					local item, why = find(notes_told[edit.page.note], true)
					if not item then return next_(why) end
					local block = twin(edit.page.document.blocks, item.read.document.blocks, edit.block)
					if not block then return next_("this block isn't on this page") end
					local content, no = notation.say(item.content, item.read, block, edit.taken, edit.put)
					return next_(put(item, content and { key = item.key, content = content }, no))
				else
					local item, why = find(notes_told[edit.page.note], true)
					local do_change = edit.page.document.change
					if not item or not do_change then return next_(why or "it can't be changed") end
					local block = edit.block
					if block.is ~= "heading" then return next_("this isn't a heading") end
					local number = 0
					for i, one in ipairs(documents.texts(edit.page.document.blocks)) do if one == block then number = i end end
					local all = { { is = "new text", block = block, from_byte = 0, to_byte = #block.text, text = edit.text } }
					--: is(all, List(documents.Change))
					steps.now(do_change(all, function(result)
						if result.is ~= "done" then return next_(results.why(result)) end
						for _, loss in ipairs(result.value.losses) do lose(loss.what, loss.why, loss.content) end
						local bad = put(item, { key = item.key, content = result.value.value.content }, nil)
						if bad then return next_(bad) end
						local now = documents.texts(item.read.document.blocks)[number]
						local part = now and notation.name_part(item.content, item.read, now)
						if part then item.renamed[number] = part end
						next_(nil)
					end))
				end
			end
			--: is_function(apply, { notebooks.Edit, Function({ Optional(String) }, {}) }, {})

			-- What a link has to mean now that meant this before; nil if it's all the same.
			local function still(meant)
				--: is(meant, keepings.Meaning)
				if meant.is == "file" then return meant end
				if meant.is ~= "note" then return nil end
				local goal, part = by_key[meant.key], meant.part
				if not goal then return meant end
				local key, was = goal.key, goal.was
				if goal.is_gone or not key then return nil end
				local block, now = part and was and notation.find_part(was.read, part), nil
				--: is(now, Optional(String))
				if block and was then for i, one in ipairs(documents.texts(was.read.document.blocks)) do if one == documents.text_block(block) then now = goal.renamed[i] end end end
				return { is = "note", key = key, part = now or part }
			end
			--: is_function(still, { keepings.Meaning }, { Optional(keepings.Meaning) })

			-- Links that would lead somewhere else than before lead there again.
			local function mend()
				local is_same = true
				for _, item in ipairs(items) do
					local was = item.was
					if not was then is_same = false
					elseif not item.is_gone then
						if was.key ~= item.key or next(item.renamed) ~= nil or table.concat(notation.names_of(was.key, was.read), "\0") ~= table.concat(notation.names_of(item.key or "", item.read), "\0") then is_same = false end
					end
				end
				if is_same then return nil end
				local now = index_now()
				for _, head in ipairs(before.heads) do
					local item = by_key[head.key]
					if not item or not item.is_gone then
						local key, read, content, changes, had = item and item.key or head.key, item and item.read or head.read, item and item.content or head.content, {}, {}
						--: is(changes, List(source.Edit)); is(had, Set(String))
						local wanted = {}
						--: is(wanted, Map(Number, keepings.Meaning))
						for _, link in ipairs(head.read.links) do had[link.address] = true end
						for i, link in ipairs(read.links) do
							local meant = had[link.address] and still(notation.meaning(before, head.key, link.address)) or nil
							if meant then
								if not same_meaning(notation.meaning(now, key, link.address), meant) then
									local link_text, why = notation.relink(now, key, content:sub(link.from_source + 1, link.to_source), meant)
									if not link_text then return (why or "a link can't be changed") .. ", in " .. read.title end
									changes[#changes + 1] = { part = 1, from_source = link.from_source, to_source = link.to_source, text = link_text }
									wanted[i] = meant
								end
							end
						end
						if #changes > 0 then
							local own = item or item_of(head)
							local count_links = #read.links
							local bad = put(own, { key = own.key, content = edited(content, changes) }, nil)
							if bad then return bad end
							if #own.read.links ~= count_links then return "a link couldn't be changed in " .. read.title end
							for i, meant in pairs(wanted) do
								local link = own.read.links[i]
								if not link or not same_meaning(notation.meaning(now, key, link.address), meant) then return "a link would point somewhere else, in " .. read.title end
							end
						end
					end
				end
				return nil
			end
			--: is_function(mend, {}, { Optional(String) })

			local function finish()
				for _, edit in ipairs(edits) do
					if edit.is ~= "new note" then continue end
					local item = made[edit.blocks]
					if item then put_links_of(edit, item) end
				end
				local why = mend()
				if why then return told(results.failed(why)) end
				local writes, of, count_others = {}, {}, 0
				--: is(writes, List(Write)); is(of, Map(Item, Number))
				for _, item in ipairs(items) do
					local was, own = item.was, nil
					--: is(own, Optional(Write))
					if not was then own = { key = not is_nameless(item.key) and item.key or nil, before = nil, after = item.content, new_key = nil }
					elseif item.is_gone then own = { key = was.key, before = was.content, after = nil, new_key = nil }
					elseif item.content ~= was.content or item.key ~= was.key then
						own = { key = was.key, before = was.content, after = item.content, new_key = nil }
						if item.key ~= was.key then own.new_key = item.key end
						if not item.is_goal then count_others = count_others + 1 end
					end
					if own then
						writes[#writes + 1] = own
						of[item] = #writes
					end
				end
				if foreseen then
					local index = index_now()
					local own = { pages = {}, count_others = count_others, losses = losses } --: is(own, notebooks.Foreseen)
					for _, edit in ipairs(edits) do
						if edit.is ~= "new note" then continue end
						local item = made[edit.blocks]
						if item then own.pages[#own.pages + 1] = make_page(index, head_of(item)) end
					end
					return foreseen(results.done(own))
				end
				perform_named(steps, writes, items, of, told, function(index, done)
					local all = {}
					--: is(all, List(Note))
					for _, item in ipairs(items) do
						if item.is_goal and not item.is_gone then
							local now = done[of[item] or 0]
							local head = index.by_key[now and now.key or item.key or ""]
							if head then all[#all + 1] = make_note(head) end
						end
					end
					local changed = { notes = all, count_others = count_others, losses = losses, undo = undoing(writes, done) } --: is(changed, notebooks.Changed)
					told(results.done(changed))
				end)
			end
			--: is_function(finish, {}, {})
			local at = 0
			local function go_on(why)
				--: is(why, Optional(String))
				if why then return told(results.failed(why)) end
				at = at + 1
				local edit = edits[at]
				if edit then apply(edit, go_on) else finish() end
			end
			--: is_function(go_on, { Optional(String) }, {})
			go_on(nil)
		end)
		return steps.running
	end
	--: is_function(change_or_foresee, { List(notebooks.Edit), results.Told(notebooks.Changed), Optional(results.Told(notebooks.Foreseen)) }, { Running })
	local function change(edits, told)
		--: is(edits, List(notebooks.Edit)); is(told, results.Told(notebooks.Changed))
		return change_or_foresee(edits, told, nil)
	end
	--: is_function(change, { List(notebooks.Edit), results.Told(notebooks.Changed) }, { Running })
	local function foresee(edits, told)
		--: is(edits, List(notebooks.Edit)); is(told, results.Told(notebooks.Foreseen))
		return change_or_foresee(edits, function(result) if result.is ~= "done" then told(result) else return end end, told)
	end
	--: is_function(foresee, { List(notebooks.Edit), results.Told(notebooks.Foreseen) }, { Running })

	-- One note that is there, or a new one: make(Index) says what it's to be.
	local function place(make, told)
		--: is(make, Function({ Index }, { Optional(keepings.Placed), Optional(String) })); is(told, results.Told(Note))
		local steps, times = results.steps(), 0
		local function try()
			times = times + 1
			load(steps, told, function(index)
				local placed, why = make(index)
				if not placed then return told(results.failed(why or "it can't be written here")) end
				local there = index.by_key[placed.key or ""]
				local write = { key = placed.key, before = there and there.content, after = placed.content, new_key = nil } --: is(write, Write)
				if there and there.content == placed.content then return told(results.done(make_note(there))) end
				perform(steps, { write }, function(trouble)
					-- Somebody else has just written there.
					if trouble.is == "failed" and times < TIMES then return try() end
					told(trouble)
				end, function(now, done)
					local first = done[1]
					local head = now.by_key[first and first.key or ""]
					if head then told(results.done(make_note(head))) else told({ is = "unclear", why = "it was written, but no longer exists" }) end
				end)
			end)
		end
		--: is_function(try, {}, {})
		try()
		return steps.running
	end
	--: is_function(place, { Function({ Index }, { Optional(keepings.Placed), Optional(String) }), results.Told(Note) }, { Running })

	local function text_of(head)
		--: is(head, Head)
		return { is = "text", name = "text", text = documents.plain(head.read.document.blocks) }
	end
	--: is_function(text_of, { Head }, { property.Property })
	local own = { name = options.name, change = change, foresee = foresee, find = function(wanted, told)
		--: is(wanted, List(property.Condition)); is(told, results.Told(results.Part(Note)))
		local steps = results.steps()
		load(steps, told, function(index)
			local all = {}
			--: is(all, List(Note))
			for _, head in ipairs(index.heads) do
				local note = make_note(head)
				local known = notebooks.properties_of(note)
				known[#known + 1] = text_of(head)
				if property.fits(known, wanted) then all[#all + 1] = note end
			end
			told(results.part(all, nil))
		end)
		return steps.running
	end, find_one = function(key, told)
		local steps = results.steps()
		load(steps, told, function(index)
			local head = index.by_key[key]
			told(results.done(head and make_note(head)))
		end)
		return steps.running
	end, write_down = function(text, told)
		return place(function(index) return notation.jot(index, text) end, told)
	end } --: is(own, notebooks.Notebook)

	if notation.has_days then
		own.note_of_day = function(day, told)
			--: is(day, days.Day); is(told, results.Told(Note))
			if not days.is_real(day) then return later(told, results.failed("there is no such day")) end
			return place(function(index)
				local head = index.of_day[keepings.day_text(day)]
				if head then return { key = head.key, content = head.content }, nil end
				return notation.add(index, { title = nil, day = day, text = "", properties = {} })
			end, told)
		end
	end

	local add_file = keeping.add_file
	if add_file then
		own.add_file = function(file, told)
			--: is(told, results.Told(notebooks.AttachedFile))
			return add_file(file, function(added) if added.is == "done" then told(results.done(make_file(added.value))) else told(added) end end)
		end
	end

	local follow = keeping.follow
	if follow then
		own.follow_changes = function(follower)
			--: is(follower, results.Follower(notebooks.Happening))
			local is_over, is_looking, is_again, known, following = false, false, false, nil, nil
			--: is(known, Optional(Map(String, Head))); is(following, Optional(Running))
			local steady = results.steady(follower)
			-- What was heard of since it was looked at last; is_any: it can be more than that.
			local heard, is_any = {}, true
			--: is(heard, Map(String, Boolean)); is(is_any, Boolean)
			local function look()
				if is_over then return end
				if is_looking then
					is_again = true
					return
				end
				is_looking, is_again = true, false
				local function ended()
					is_looking = false
					if is_again then look() end
				end
				local wanted, is_all = heard, is_any
				heard, is_any = {}, false
				load(results.steps(), function(trouble)
					if is_over then return end
					is_any = true
					steady.interrupted(results.why(trouble))
					ended()
				end, function(index)
					if is_over then return end
					local last = known
					if last and not is_all then
						steady.started({ can_have_missed_some = false })
						for key in pairs(wanted) do
							local old, head = last[key], index.by_key[key]
							last[key] = head
							if old and not head then steady.heard({ is = "removed", note = make_note(old) })
							elseif head and not old then steady.heard({ is = "added", note = make_note(head) })
							elseif old and head and old.content ~= head.content then steady.heard({ is = "changed", note = make_note(head) }) end
							if is_over then return end
						end
						return ended()
					end
					local now = {}
					--: is(now, Map(String, Head))
					for _, head in ipairs(index.heads) do now[head.key] = head end
					known = now
					steady.started({ can_have_missed_some = false })
					if last then
						for key, head in pairs(last) do if not now[key] then steady.heard({ is = "removed", note = make_note(head) }) end end
						for _, head in ipairs(index.heads) do
							local old = last[head.key]
							if not old then steady.heard({ is = "added", note = make_note(head) })
							elseif old.content ~= head.content then steady.heard({ is = "changed", note = make_note(head) }) end
							if is_over then return end
						end
					end
					ended()
				end)
			end
			--: is_function(look, {}, {})
			count_following = count_following + 1
			following = follow(function(key)
				heard_something(key)
				if key then heard[key] = true else is_any = true end
				look()
			end, function(trouble)
				-- Nobody hears anything from here on, so nothing is known without looking.
				heard_something(nil)
				count_following = count_following - 1
				if is_over then return end
				steady.interrupted(results.why(trouble))
			end)
			look()
			return { stop = function()
				if is_over then return end
				is_over = true
				heard_something(nil)
				count_following = count_following - 1
				if following then following.stop() end
			end }
		end
	end

	local heads_of, follow_changes = weak_map(), own.follow_changes
	--: is(heads_of, Map(Note, Head))
	local follow_all, is_hearing = nil, nil
	--: is(follow_all, Optional(sources.Follow)); is(is_hearing, Optional(Function({}, { Boolean })))
	if follow_changes then follow_all, is_hearing = sources.following(follow_changes, function(happening) return happening.note.key end) end
	local function whole(head)
		--: is(head, Head)
		local note, known = make_note(head), seen[head.key]
		heads_of[note] = head
		return { key = head.key, stamp = known and known.version or "", thing = note }
	end
	--: is_function(whole, { Head }, { changes.Changed(Note) })
	notebooks.sources[own] = { list_changes = function(known, told)
		local steps = results.steps()
		load(steps, told, function(index)
			local listed = {}
			--: is(listed, List(changes.Listed))
			for i, head in ipairs(index.heads) do
				local last = seen[head.key]
				listed[i] = { key = head.key, stamp = last and last.version or "" }
			end
			steps.now(changes.compare(known, listed, told, function(same, others)
				local new = changes.none(true) --: is(new, changes.Changes(Note))
				new.same = same
				for _, one in ipairs(others) do
					local head = index.by_key[one.key]
					if head then new.changed[#new.changed + 1] = whole(head) end
				end
				told(results.done(new))
			end))
		end)
		return steps.running
	end, find_several = function(wanted, told)
		local steps = results.steps()
		load(steps, told, function(index)
			local found = { there = {}, losses = {} } --: is(found, sources.Found(Note))
			for _, key in ipairs(wanted) do
				local head = index.by_key[key]
				if head then found.there[key] = whole(head) end
			end
			told(results.done(found))
		end)
		return steps.running
	end, ask_for = function(_, note, _, next_)
		local known, head = notebooks.properties_of(note), heads_of[note]
		if head then known[#known + 1] = text_of(head) end
		return next_(known, nil)
	end, follow = follow_all, is_heard = function() return is_hearing ~= nil and is_hearing() and not keeping.is_heard_late end, again_ms = sources.AGAIN_MS, is_tree = false, version = "1" }
	return own
end
