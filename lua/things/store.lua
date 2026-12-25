-- Things that are kept: what a program sees of a store. What it promises, and what can't be changed about it, is in docs/store.md.
--
--   store.open({ library, memory, path, random, clock, now_ms, log }) -> keeper, or nil and why. The first five are those of things.kept.
--     now_ms: a clock of which only differences count; log(message) is told of what goes wrong when nobody waits for it any more;
--     contents: things.contents, or nil for a store without large contents; later(), or nil: called when there is something to do for
--     keeper.work; helper: things.helping's, or nil
--   Nothing here takes longer than a moment, so a window can call all of it. What would take longer goes on in keeper.work:
--   lists of very many things, and changes while another process is writing. Without a helper that is also where words are read, things
--   are sorted, and now and then the disk is waited for. linux.stores opens a store with a helper, and calls `work` itself
-- What is handed on is a record of functions, and nothing leads from it to more than it says: it has no field with the store in it.
-- Whoever is handed one can use all of it. For less, hand on less:
--   keeper: everything, and the only one that says who is speaking
--   store: all things, or a thing with what is on it (within), always in the name of the same author
--   thing: read, changed, its history, and all that it links to. Not what links to it, except its parts
--   look: a thing as it is, or was, to read only. What it links to are looks as well
local c_rows = require("c.rows")
local contents_of_stores = require("things.contents")
local found = require("things.found")
local fold = require("unicode.folding")
local hash = require("web.hash")
local kept_things = require("things.kept")
local memories = require("bind.memory")
local packed = require("things.packed")

local M = {}

-- program: "" for a person. version: of the program and of what else decides what it says, such as a model
--: Author = { program = String, version = String }
--: Plain = OneOf(String, Number, Boolean)
-- What the words for a change are made of. A record stands for what a field says before or after the change, and comes from the thing's
-- `before` and `after`. It's looked up when the words are read, so what was erased or thinned out is gone from them, too. A value
-- written into a String isn't
--: Word = OneOf(String, { thing = String, field = String, after = Boolean })
-- What one handed-out record may do. root: the thing that a smaller store is about. at: the change after which it's read; nil for now
--: Scope = { kept = kept_things.Kept, shared = Shared, issued = Issued, author = Author, root = Optional(String), at = Optional(Number) }
-- The things and words that were handed out here and what each stands for, as anybody can make a table that looks like one, or change it.
--: Given = { scope = Scope, id = String }
--: Meant = { thing = String, field = String, after = Boolean }
--: Issued = { things = Map(Thing, Given), words = Map(Word, Meant), contents = Map(Content, Named) }
-- Bytes of any size that never change: a picture, a film. hash: SHA-256, as hexadecimal digits. read(at, count) -> bytes from `at` on (from
-- 0), fewer at the end, or nil and why. It waits for the disk, so a window asks for little
--: Content = { hash = String, size = Number, read = Function({ Number, Number }, { Optional(String), Optional(String) }) }
--: Named = { hash = String, size = Number }
-- done(content, why): called later, never at once
--: Taken = Function({ Optional(Content), Optional(String) }, {})
-- Bytes that come in pieces. write(bytes) -> true, or nil and why. After finish or drop it's over
--: Coming = { write = Function({ String }, { Optional(Boolean), Optional(String) }), finish = Function({ Taken }, {}), drop = Function({}, {}) }

-- content: nil if there's none in this field. parts(with_deleted)
--: Look = { id = String, text = Function({ String }, { Optional(String) }), number = Function({ String }, { Optional(Number) }), flag = Function({ String }, { Optional(Boolean) }),
--:     content = Function({ String }, { Optional(Content) }),
--:     link = Function({ String }, { Optional(Look) }), links = Function({ String }, { List(Look) }), parts = Function({ Optional(Boolean) }, { List(Look) }), is_gone = Function({}, { Boolean }) }
-- What a thing says in one field, as somebody says it. link: an id
--: Said = { value = Optional(Plain), link = Optional(String), content = Optional(Content), author = Author }
-- One value that a field had, looked up when it's asked for. says: nil if it was somebody else's change and a program is asking.
-- ended: the change that ended it, nil if it's still so
--: Was = { value = Function({}, { Optional(Plain) }), link = Function({}, { Optional(String) }), content = Function({}, { Optional(Content) }), author = Author, change = Number, time = Number, says = Optional(String), ended = Optional(Number) }
-- things: the ids of what it wrote to
--: Entry = { change = Number, time = Number, author = Author, says = Optional(String), things = Function({}, { List(String) }) }
-- left: what was written since by others, or elsewhere, and is therefore left as it is
-- Called when a change that had to wait was done, or with why it failed
--: Ended = Function({ Optional(String) }, {})
--: Back = { changed = List(String), left = List(String) }
-- An undo of its own. says: what going back would take back and going forth would do again. step(forth)
-- -> nil: it waits its turn, and ended(why, back) is called when it was done or failed
--: Doing = { change = Function({ List(Word), Function({}, {}), Optional(Ended) }, { Boolean }), says = Function({}, { Optional(String), Optional(String) }),
--:     step = Function({ Boolean, Optional(Function({ Optional(String), Optional(Back) }, {})) }, { Optional(Back) }) }
-- set: nil says that there is nothing, whatever a program says. unsay takes back what was said, so that what others say counts again.
-- set_content: one that was handed out by this store. Knowing a hash isn't enough
-- delete: with all that is on it. restore: takes that back, with what was deleted by the same change
-- add: at is the place among the others, between those of its neighbors, as text. Added twice, it's there once
-- was, log: newest first, at most `most` from before the change `before`; nil: from now, 100. at: after that change; 0: before all
-- put_back: writes what the field, or all of the thing, said then. It's part of a change, like `set`
--: Thing = { id = String, text = Function({ String }, { Optional(String) }), number = Function({ String }, { Optional(Number) }), flag = Function({ String }, { Optional(Boolean) }),
--:     link = Function({ String }, { Optional(Thing) }), links = Function({ String }, { List(Thing) }), content = Function({ String }, { Optional(Content) }), parts = Function({ Optional(Boolean) }, { List(Thing) }), is_gone = Function({}, { Boolean }),
--:     said = Function({ String }, { List(Said) }), look = Function({}, { Look }),
--:     set = Function({ String, Optional(Plain) }, {}), set_link = Function({ String, Optional(Thing) }, {}), set_content = Function({ String, Optional(Content) }, {}), unsay = Function({ String }, {}),
--:     add = Function({ String, Thing, String }, {}), take = Function({ String, Thing }, {}), delete = Function({}, {}), restore = Function({}, {}),
--:     before = Function({ String }, { Word }), after = Function({ String }, { Word }),
--:     change = Function({ List(Word), Function({}, {}), Optional(Ended) }, { Boolean }), doing = Function({ String }, { Doing }),
--:     was = Function({ String, Optional(Number), Optional(Number) }, { List(Was) }), at = Function({ Number }, { Look }),
--:     log = Function({ Optional(Number), Optional(Number) }, { List(Entry) }), put_back = Function({ Number, Optional(String) }, {}) }
-- links: field -> the id of a thing that it has to link to, or several, all of them. with_parts: what is on it, and on that, counts as
-- its own: each link and the words can be on another part. All of it has to hold. words: anywhere in its texts, also a part of a word, as
-- unicode.folding makes them the same. order: a field, "title" if it isn't there. Numbers come first, then texts, folded, then those without
--: Query = { kind = Optional(String), links = Optional(Map(String, OneOf(String, List(String)))), with_parts = Optional(Boolean), words = Optional(String), order = Optional(String) }
-- thing(id) -> nil if it isn't in this store. named: the same thing for the same name, at every place; in a smaller store, only its own
-- change(says, f, ended) -> true: all that f writes is one change: all of it or, after an error, nothing. Nothing is written outside of one.
--   False: another process is writing, and still was after a moment. Then it waits its turn, before all later ones: f runs in keeper.work, as
--   soon as nobody else writes, and ended() is called, or ended(why) if it failed. So f reads what it needs itself
-- receive() -> where the bytes of a new content go, or nil and why
-- moment(time) -> the last change until then. at(change).find looks at how everything was. put_back: all that changed since
--: Then = { thing = Function({ String }, { Optional(Look) }), find = Function({ Query }, { found.Result }) }
--: Store = { receive = Function({}, { Optional(Coming), Optional(String) }), thing = Function({ String }, { Optional(Thing) }), new = Function({}, { Thing }), named = Function({ String }, { Thing }),
--:     change = Function({ List(Word), Function({}, {}), Optional(Ended) }, { Boolean }), doing = Function({ String }, { Doing }), find = Function({ Query }, { found.Result }),
--:     within = Function({ Thing }, { Store }), log = Function({ Optional(Number), Optional(Number) }, { List(Entry) }), moment = Function({ Number }, { Number }),
--:     at = Function({ Number }, { Then }), put_back = Function({ Number }, {}) }
-- person: the store as the person at the device has it. for_program(author, thing): what a program is handed, all of it or a thing with
-- what's on it. notice() -> whether another process changed something, and tells who reads it; before each picture, and now and then
-- without one. work(ms) -> after how many ms it should be called again, or nil if there is no more: goes on for about
-- so long with what isn't done yet. waiting() -> how many changes wait their turn: whoever shows that says that something else is storing.
-- take_in(path, done): makes a content of a file, as it is now; the file stays. taking() -> how many contents aren't in yet; closing
-- loses them. path_of(content) -> its file, to open it with sys.open_picture and so on; nobody may write to it. settle(done) ->
-- whether all of it would survive a power cut now; if not, done() is called as soon as it would. close() stores the changes that still
-- wait -> how many are lost, as another process was writing for some seconds without a pause
--: Keeper = { person = Store, for_program = Function({ Author, Optional(Thing) }, { Store }), notice = Function({}, { Boolean }), work = Function({ Number }, { Optional(Number) }),
--:     take_in = Function({ String, Taken }, {}), taking = Function({}, { Number }), path_of = Function({ Content }, { String }),
--:     waiting = Function({}, { Number }), settle = Function({ Function({}, {}) }, { Boolean }), close = Function({}, { Number }) }
--: Options = { library = c_rows.Library, memory = memories.Memory, path = String, random = Function({ Number }, { String }), clock = Function({}, { Number }),
--:     contents = Optional(contents_of_stores.Contents), now_ms = Function({}, { Number }), log = Function({ String }, {}), later = Optional(Function({}, {})), helper = Optional(Helper) }
-- Another process, which does for this one what takes long. tidy(): there may be something. settle(done): calls done() once all that was
-- written until now is on the disk. is_there() -> false once it has ended; then this process does it. What it was asked, too: done(false)
-- take(name, path, done): contents:taking there; done(true, hash, size, why)
--: Helper = { take = Function({ String, Optional(String), Function({ Boolean, Optional(String), Optional(Number), Optional(String) }, {}) }, {}),
--:     tidy = Function({}, {}), settle = Function({ Function({ Boolean }, {}) }, {}), is_there = Function({}, { Boolean }), close = Function({}, {}) }
-- A change that waits. run(is_again) -> whether it was done
--: Waiting = { run = Function({ Boolean }, { Boolean }), ended = Ended }
-- What all that is handed out by one keeper shares. queue: the changes that wait, the first one first
-- done: tells that something was written
--: Shared = { kept = kept_things.Kept, lists = found.Lists, queue = List(Waiting), later = Function({}, {}), tidy = Function({}, {}), log = Function({ String }, {}),
--:     contents = Optional(contents_of_stores.Contents), take = Function({ String, Optional(String), Taken, Optional(String) }, {}) }

local PERSON = { program = "", version = "" }
--: is(PERSON, Author)

-- So deep can parts be on parts.
local DEEP = 100
local MOST = 100
-- How long closing waits for another process, for the sake of changes that aren't stored yet.
local CLOSING_MS = 5000
-- How long until what another process is in the way of, or has to do first, is tried again.
local AGAIN_MS = 20

-- Reading -----------------------------------------------------------------------------------------------------------------

-- 0 for a person; nil for a program that never said anything.
local function source_of(scope)
	--: is(scope, Scope)
	if scope.author.program == "" then return 0 end
	return scope.kept:name(scope.author.program)
end
--: is_function(source_of, { Scope }, { Optional(Number) })

local function inside(scope, id)
	--: is(scope, Scope)
	--: is(id, String)
	local root = scope.root
	if not root or id == root then return true end
	local kept = scope.kept
	local thing, top = kept:find(id), kept:find(root)
	for _ = 1, DEEP do
		thing = thing and kept:on(thing, nil)
		if not thing then return false end
		if thing == top then return true end
	end
	return false
end
--: is_function(inside, { Scope, String }, { Boolean })

-- What is heard in a field, packed.
local function read(scope, id, field)
	--: is(scope, Scope)
	--: is(id, String); is(field, String)
	local kept = scope.kept
	kept.changes:read(id)
	if field ~= "title" and not inside(scope, id) then error("only the title of this can be read here", 0) end
	local thing, name = kept:find(id), kept:name(field)
	if not thing or not name then return nil end
	return (kept:heard(thing, name, 0, scope.at))
end
--: is_function(read, { Scope, String, String }, { Optional(String) })

local function plain(scope, id, field)
	--: is(scope, Scope)
	--: is(id, String); is(field, String)
	local value = read(scope, id, field)
	return value and packed.plain(value)
end
--: is_function(plain, { Scope, String, String }, { Optional(Plain) })

local function text(scope, id, field)
	--: is(scope, Scope)
	--: is(id, String); is(field, String)
	local value = plain(scope, id, field)
	if type(value) == "string" then return value end
	return nil
end
--: is_function(text, { Scope, String, String }, { Optional(String) })

local function number(scope, id, field)
	--: is(scope, Scope)
	--: is(id, String); is(field, String)
	local value = plain(scope, id, field)
	if type(value) == "number" then return value end
	return nil
end
--: is_function(number, { Scope, String, String }, { Optional(Number) })

local function flag(scope, id, field)
	--: is(scope, Scope)
	--: is(id, String); is(field, String)
	local value = plain(scope, id, field)
	if type(value) == "boolean" then return value end
	return nil
end
--: is_function(flag, { Scope, String, String }, { Optional(Boolean) })

local function linked_id(scope, value)
	--: is(scope, Scope)
	--: is(value, Optional(String))
	local thing = value and packed.linked(value)
	return thing and scope.kept:id(thing)
end
--: is_function(linked_id, { Scope, Optional(String) }, { Optional(String) })

local function content_of(scope, value)
	--: is(scope, Scope)
	--: is(value, Optional(String))
	if not value then return nil end
	local hashed, size = packed.contained(value)
	local contents = scope.shared.contents
	if not hashed then return nil end
	local content = { hash = hash.hex(hashed), size = size, read = function(at, count)
			--: is(at, Number); is(count, Number)
			if not contents then return nil, "this store was opened without its contents" end
			return contents:read(hashed, at, count)
		end }
	--: is(content, Content)
	scope.issued.contents[content] = { hash = hashed, size = size }
	return content
end
--: is_function(content_of, { Scope, Optional(String) }, { Optional(Content) })

-- The ids of a set, in their order.
local function links(scope, id, field)
	--: is(scope, Scope)
	--: is(id, String); is(field, String)
	read(scope, id, field)
	local kept, ids, places = scope.kept, {}, {}
	--: is(ids, List(String))
	--: is(places, Map(String, String))
	local thing, name = kept:find(id), kept:name(field)
	if not thing or not name then return ids end
	for _, one in ipairs(kept:in_set(thing, name, scope.at)) do
		local item = kept:id(one.item)
		ids[#ids + 1], places[item] = item, one.place
	end
	table.sort(ids, function(a, b)
		--: is(a, String)
		--: is(b, String)
		if places[a] == places[b] then return a < b end
		return (places[a] or "") < (places[b] or "")
	end)
	return ids
end
--: is_function(links, { Scope, String, String }, { List(String) })

-- What is on it, by their ids.
local function parts(scope, id, with_deleted)
	--: is(scope, Scope)
	--: is(id, String)
	--: is(with_deleted, Optional(Boolean))
	read(scope, id, "of")
	local kept, at, ids, known = scope.kept, scope.at, {}, {}
	--: is(ids, List(String))
	--: is(known, Map(Number, Boolean))
	kept.changes:read("parts/" .. id)
	local thing, of = kept:find(id), kept:name("of")
	if not thing or not of then return ids end
	local function add(part)
		--: is(part, Number)
		if known[part] then return end
		known[part] = true
		local value = kept:heard(part, of, 0, at)
		if value and packed.linked(value) == thing and (with_deleted or not kept:is_gone(part, at)) then ids[#ids + 1] = kept:id(part) end
	end
	for _, part in ipairs(kept:linking(of, thing, 0, 2 ^ 31)) do add(part) end
	-- What was on it then and isn't any more has changed since.
	if at then kept:changed_since(at, 2 ^ 53, 2 ^ 31, add) end
	table.sort(ids)
	return ids
end
--: is_function(parts, { Scope, String, Optional(Boolean) }, { List(String) })

-- Words -------------------------------------------------------------------------------------------------------------------

-- 0, a length and a text; 1 or 2, a thing and a field: what it says before or after the change; 3 and a change: that one's words.
local function pack_words(scope, says)
	--: is(scope, Scope)
	--: is(says, List(Word))
	local kept, out = scope.kept, {}
	--: is(out, List(String))
	for i, word in ipairs(says) do
		if type(word) == "string" then
			if not packed.is_text(word) then error("not words: they aren't UTF-8", 0) end
			out[i] = "\0" .. packed.number(#word) .. word
		else
			local meant = scope.issued.words[word]
			if not meant then error("words come from the `before` and `after` of a thing", 0) end
			out[i] = (meant.after and "\2" or "\1") .. packed.number(kept:add(meant.thing)) .. packed.number(kept:add_name(meant.field))
		end
	end
	return table.concat(out)
end

local function words_of(scope, n)
	--: is(scope, Scope)
	--: is(n, Number)
	local kept, said = scope.kept, {}
	--: is(said, List(String))
	local change = kept:changed(n)
	if not change then return nil end
	-- A program reads what it said itself, as others say more than it may know.
	if scope.author.program ~= "" and change.program ~= scope.author.program then return nil end
	local says, at = change.says, 1
	while at <= #says do
		local kind, thing, field = says:byte(at), 0, 0
		at = at + 1
		thing, at = packed.read(says, at)
		if kind == 0 then
			said[#said + 1] = says:sub(at, at + thing - 1)
			at = at + thing
		elseif kind == 3 then
			said[#said + 1] = words_of(scope, thing) or "…"
		else
			field, at = packed.read(says, at)
			local value = nil
			--: is(value, Optional(String))
			-- What was in reach when it was written may not be any more.
			if kept:text(field) == "title" or inside(scope, kept:id(thing)) then value = kept:heard(thing, field, 0, kind == 2 and n or n - 1) end
			local shown = value and packed.plain(value)
			said[#said + 1] = shown ~= nil and tostring(shown) or "…"
		end
	end
	return table.concat(said)
end
--: is_function(words_of, { Scope, Number }, { Optional(String) })

-- History -----------------------------------------------------------------------------------------------------------------

local function entry_of(scope, n)
	--: is(scope, Scope)
	--: is(n, Number)
	local change = scope.kept:changed(n)
	if not change then return nil end
	local wrote = change.wrote
	return { change = n, time = change.time, author = { program = change.program, version = change.version }, says = words_of(scope, n),
		things = function()
			local ids, known = {}, {}
			--: is(ids, List(String))
			--: is(known, Map(Number, Boolean))
			packed.each_address(wrote, function(thing)
				--: is(thing, Number)
				if known[thing] then return end
				known[thing] = true
				local id = scope.kept:id(thing)
				if inside(scope, id) then ids[#ids + 1] = id end
			end)
			return ids
		end }
end
--: is_function(entry_of, { Scope, Number }, { Optional(Entry) })

-- The last changes to some things, from their own past, so that a long history of others costs nothing.
local function log_of(scope, ids, before, most)
	--: is(scope, Scope)
	--: is(ids, List(String))
	--: is(before, Number); is(most, Number)
	local kept, known, numbers, list = scope.kept, {}, {}, {}
	--: is(known, Map(Number, Boolean))
	--: is(numbers, List(Number))
	--: is(list, List(Entry))
	local function add(n)
		--: is(n, Optional(Number))
		if n and n < before and not known[n] then numbers[#numbers + 1], known[n] = n, true end
	end
	for _, id in ipairs(ids) do
		kept.changes:read(id)
		local thing = kept:find(id)
		for _, address in ipairs(thing and kept:addresses(thing, nil) or {}) do
			for _, one in ipairs(kept:began(address, before, most)) do
				add(one.made)
				add(one.ended)
			end
		end
	end
	table.sort(numbers, function(a, b)
		--: is(a, Number)
		--: is(b, Number)
		return a > b
	end)
	for i = 1, math.min(#numbers, most) do list[#list + 1] = entry_of(scope, numbers[i] or 0) end
	return list
end

-- The ids of a thing and all that is on it, also what was deleted, but not what was moved away.
local function all_inside(scope, root)
	--: is(scope, Scope)
	--: is(root, String)
	local kept, ids, known = scope.kept, { root }, { [root] = true }
	--: is(known, Map(String, Boolean))
	local of, i = kept:name("of"), 1
	while ids[i] do
		local id = ids[i] or ""
		kept.changes:read("parts/" .. id)
		local thing = kept:find(id)
		for _, part in ipairs(thing and of and kept:linking(of, thing, 0, 2 ^ 31) or {}) do
			local other = kept:id(part)
			local value = kept:heard(part, of or 0, 0, nil)
			if not known[other] and value and packed.linked(value) == thing then ids[#ids + 1], known[other] = other, true end
		end
		i = i + 1
	end
	return ids
end

local function log_of_store(scope, before, most)
	--: is(scope, Scope)
	--: is(before, Number); is(most, Number)
	if scope.root then return log_of(scope, all_inside(scope, scope.root), before, most) end
	scope.kept.changes:read("*")
	local list, n = {}, math.min(before - 1, scope.kept:last())
	--: is(list, List(Entry))
	while n > 0 and #list < most do
		list[#list + 1] = entry_of(scope, n)
		n = n - 1
	end
	return list
end

local function was(scope, id, field, before, most)
	--: is(scope, Scope)
	--: is(id, String); is(field, String)
	--: is(before, Number); is(most, Number)
	read(scope, id, field)
	local kept, all, list = scope.kept, {}, {}
	--: is(all, List(Was))
	--: is(list, List(Was))
	local thing, name = kept:find(id), kept:name(field)
	if not thing or not name then return list end
	for _, address in ipairs(kept:addresses(thing, name)) do
		if address.item == 0 then
			for _, one in ipairs(kept:began(address, before, most)) do
				local made, change = one.made, kept:changed(one.made)
				local function value() return (kept:valid(thing, name, address.source, 0, made)) end
				if change then
					local entry = { value = function()
							local bytes = value()
							return bytes and packed.plain(bytes)
						end, link = function() return linked_id(scope, value()) end, content = function() return content_of(scope, value()) end,
						author = { program = change.program, version = change.version }, change = made, time = change.time, says = words_of(scope, made), ended = one.ended }
					--: is(entry, Was)
					all[#all + 1] = entry
				end
			end
		end
	end
	table.sort(all, function(a, b)
		--: is(a, Was)
		--: is(b, Was)
		return a.change > b.change
	end)
	for i = 1, math.min(#all, most) do list[i] = all[i] end
	return list
end
--: is_function(was, { Scope, String, String, Number, Number }, { List(Was) })

-- Writing -----------------------------------------------------------------------------------------------------------------

-- Who is changing something in each open store.
local writing = weak_map()
--: is(writing, Map(kept_things.Kept, Author))

local function write(scope, id, field, item, value)
	--: is(scope, Scope)
	--: is(id, String); is(field, String)
	--: is(item, Optional(String))
	--: is(value, Optional(String))
	local kept, root = scope.kept, scope.root
	local author = writing[kept]
	if not author then error("nothing is written outside of a change", 0) end
	if author ~= scope.author then error("this change is somebody else's", 0) end
	local thing = kept:add(id)
	local source = scope.author.program == "" and 0 or kept:add_name(scope.author.program)
	if root and not inside(scope, id) then
		-- Neither what others said something about nor what they only link to until now.
		if not kept:is_new(thing) then error("this can't be changed here", 0) end
		if kept:is_gone(kept:add(root), nil) then error("what this would be on is deleted", 0) end
		-- What is made in a smaller store belongs to its thing.
		kept:put(thing, kept:add_name("of"), source, 0, packed.link(kept:add(root)))
	end
	-- Else a program could move what is in a smaller store to somewhere else, or something else into it.
	if root and field == "of" then
		local to = value and packed.linked(value)
		if id == root or item or not to or not inside(scope, kept:id(to)) then error("this can't be moved out of here", 0) end
	end
	kept:put(thing, kept:add_name(field), source, item and kept:add(item) or 0, value)
end

-- With all that is on it, but not again what is deleted already: so `restore` knows what went at once.
local function delete(scope, id)
	--: is(scope, Scope)
	--: is(id, String)
	local kept = scope.kept
	for i, other in ipairs(all_inside(scope, id)) do
		local thing = kept:find(other)
		if i == 1 or thing and not kept:is_gone(thing, nil) then write(scope, other, "gone", nil, packed.value(true)) end
	end
end

local function restore(scope, id)
	--: is(scope, Scope)
	--: is(id, String)
	if flag(scope, id, "gone") ~= true then return end
	local kept, thing, gone, source = scope.kept, scope.kept:find(id), scope.kept:name("gone"), source_of(scope)
	if not thing or not gone then return end
	local _, made = kept:heard(thing, gone, 0, nil)
	local on, all, is_circle = kept:on(thing, nil), all_inside(scope, id), false
	-- Things can be on each other in a circle, and then come back together.
	for _, other in ipairs(all) do is_circle = is_circle or kept:find(other) == on end
	if on and not is_circle and kept:is_gone(on, nil) then error("what this is on is deleted", 0) end
	for _, other in ipairs(all) do
		local part = kept:find(other) or 0
		local value, when = kept:heard(part, gone, 0, nil)
		if value == "t" and when == made then
			if source and kept:valid(part, gone, source, 0, nil) then write(scope, other, "gone", nil, nil) end
			-- Somebody else said it.
			if kept:is_gone(part, nil) then write(scope, other, "gone", nil, packed.NOTHING) end
		end
	end
end

-- The id of a thing that somebody hands in to link to it. A link gives whoever has this one what is behind it, so it has to be one that
-- they could have themselves: from the same store and in the same name. An id that somebody only knows isn't.
local function linkable(scope, thing)
	--: is(scope, Scope)
	--: is(thing, Thing)
	local given = scope.issued.things[thing]
	if not given then error("this is no thing of this store", 0) end
	local other = given.scope
	if other.author ~= scope.author or other.root and other.root ~= scope.root then error("this is a thing of another store than this one", 0) end
	return given.id
end

-- Changes that wait their turn go first, so that they come in the order in which they were made. is_again: they don't wait for the
-- other process, not even a moment. -> whether none is left
local function do_waiting(shared, is_again)
	--: is(shared, Shared)
	--: is(is_again, Boolean)
	while shared.queue[1] and not writing[shared.kept] do
		local first = shared.queue[1]
		if not first.run(is_again) then return false end
	end
	return #shared.queue == 0
end

-- ended: called only if it isn't done at once. -> whether it is
local function perform(scope, doing, says, f, ended)
	--: is(scope, Scope)
	--: is(doing, String)
	--: is(says, Function({}, { String }))
	--: is(f, Function({}, {}))
	--: is(ended, Optional(Ended))
	local kept, shared = scope.kept, scope.shared
	if writing[kept] then error("a change inside of a change", 0) end
	local making = { says = "", program = scope.author.program, version = scope.author.version, doing = doing }
	--: is(making, kept_things.Making)
	-- -> "done", "locked", or nil and why it failed
	local function try(is_again)
		--: is(is_again, Boolean)
		local result, why = attempt(function()
			return kept:change(making, function()
				writing[kept] = scope.author
				f()
				making.says = says()
			end, is_again) and "done" or "locked"
		end)
		writing[kept] = nil
		return result, why
	end
	--: is_function(try, { Boolean }, { Optional(String), Optional(String) })
	if do_waiting(shared, true) then
		local result, why = try(false)
		if result == "done" then
			shared.tidy()
			return true
		end
		if not result then error(why or "", 0) end
	end
	local waiting = { ended = ended or function() end, run = function(is_again)
			--: is(is_again, Boolean)
			local result, why = try(is_again)
			if result == "locked" then return false end
			table.remove(shared.queue, 1)
			shared.tidy()
			kept.changes:tell("waiting")
			if ended then ended(why) elseif why then shared.log("a change that had to wait failed: " .. why) end
			return true
		end }
	--: is(waiting, Waiting)
	shared.queue[#shared.queue + 1] = waiting
	kept.changes:tell("waiting")
	shared.later()
	return false
end
--: is_function(perform, { Scope, String, Function({}, { String }), Function({}, {}), Optional(Ended) }, { Boolean })

-- Taking back is a change like any other, so it reaches other places and can itself be looked up.
local function step(scope, doing, forth, ended)
	--: is(scope, Scope)
	--: is(doing, String)
	--: is(forth, Boolean)
	--: is(ended, Optional(Function({ Optional(String), Optional(Back) }, {})))
	local kept, changed, left = scope.kept, {}, {}
	--: is(changed, List(String))
	--: is(left, List(String))
	local back, known = { changed = changed, left = left }, {}
	--: is(back, Back)
	--: is(known, Map(String, Boolean))
	local target = 0
	local is_done = perform(scope, "", function()
		local start = forth and "again: " or "take back: "
		return "\0" .. packed.number(#start) .. start .. "\3" .. packed.number(target)
	end, function()
		-- Asked only here, as another process may have done something until now.
		target = kept:step(doing, forth) or 0
		local change = kept:changed(target)
		if not change then return end
		local reachable, wrote = {}, change.wrote
		--: is(reachable, Map(Number, Boolean))
		-- Before anything is taken back, as that a thing is in here may be a part of it.
		packed.each_address(wrote, function(thing)
			--: is(thing, Number)
			if reachable[thing] == nil then reachable[thing] = inside(scope, kept:id(thing)) or not kept:was_there(thing, nil) end
		end)
		packed.each_address(wrote, function(thing, field, source, item)
			--: is(thing, Number); is(field, Number); is(source, Number); is(item, Number)
			local function at(n)
				--: is(n, Optional(Number))
				return (kept:valid(thing, field, source, item, n))
			end
			local present, expected, wanted = at(nil), at(target), at(target - 1)
			if forth then expected, wanted = wanted, expected end
			local is_left = present ~= expected or not reachable[thing]
			-- It already is as it should be: somebody else did the same, or it was written twice.
			if is_left and present == wanted then return end
			if not is_left then kept:put(thing, field, source, item, wanted) end
			local id = kept:id(thing)
			local key = (is_left and "l" or "c") .. id
			if not known[key] then
				known[key] = true
				local list = is_left and left or changed
				list[#list + 1] = id
			end
		end)
		kept:mark(target, not forth)
	end, function(why)
		kept.changes:wrote("doing/" .. doing)
		if ended then ended(why, not why and back or nil) end
	end)
	kept.changes:wrote("doing/" .. doing)
	return is_done and back or nil
end
--: is_function(step, { Scope, String, Boolean, Optional(Function({ Optional(String), Optional(Back) }, {})) }, { Optional(Back) })

-- Writes what the author of this scope said then. A person also says what was heard then from others, if they say something else now:
-- so it looks as it did, and no program's words are changed.
local function put_back(scope, id, change, only)
	--: is(scope, Scope)
	--: is(id, String)
	--: is(change, Number)
	--: is(only, Optional(String))
	local kept, source, is_person = scope.kept, source_of(scope), scope.author.program == ""
	local thing, field, of = kept:find(id), only and kept:name(only), kept:name("of")
	if thing and kept:is_known(thing) and not inside(scope, id) then error("this can't be changed here", 0) end
	if not thing or not source or only and not field then return end
	-- As it says all that it said, it can be restored.
	if is_person and not only and not kept:was_there(thing, change) then
		if kept:was_there(thing, nil) and not kept:is_gone(thing, nil) then delete(scope, id) end
		return
	end
	local addresses = kept:addresses(thing, field)
	local function say(one, value)
		--: is(one, packed.Address)
		--: is(value, Optional(String))
		write(scope, id, kept:text(one.field), one.item ~= 0 and kept:id(one.item) or nil, value)
	end
	for _, one in ipairs(addresses) do
		-- What is in a smaller store stays in it.
		if one.source == source and not (scope.root and one.field == of) then
			local value = kept:valid(thing, one.field, source, one.item, change)
			if value ~= kept:valid(thing, one.field, source, one.item, nil) then say(one, value) end
		end
	end
	if not is_person then return end
	for _, one in ipairs(addresses) do
		if one.source ~= 0 and not (scope.root and one.field == of) then
			local value = kept:heard(thing, one.field, one.item, change)
			if value ~= (kept:heard(thing, one.field, one.item, nil)) then say(one, value or packed.NOTHING) end
		end
	end
end

-- What is handed out ------------------------------------------------------------------------------------------------------

local look_at, thing_of, store_of

function look_at(scope, id)
	--: is(scope, Scope)
	--: is(id, String)
	local function looks(ids)
		--: is(ids, List(String))
		local list = {}
		--: is(list, List(Look))
		for i, other in ipairs(ids) do list[i] = look_at(scope, other) end
		return list
	end
	return {
		id = id,
		text = function(field) return text(scope, id, field) end,
		number = function(field) return number(scope, id, field) end,
		flag = function(field) return flag(scope, id, field) end,
		link = function(field)
			local to = linked_id(scope, read(scope, id, field))
			return to and look_at(scope, to)
		end,
		links = function(field) return looks(links(scope, id, field)) end,
		content = function(field) return content_of(scope, read(scope, id, field)) end,
		parts = function(with_deleted) return looks(parts(scope, id, with_deleted)) end,
		is_gone = function() return flag(scope, id, "gone") == true end,
	}
end
--: is_function(look_at, { Scope, String }, { Look })

local function scope_at(scope, change)
	--: is(scope, Scope)
	--: is(change, Number)
	return { kept = scope.kept, shared = scope.shared, issued = scope.issued, author = scope.author, root = scope.root, at = change }
end
--: is_function(scope_at, { Scope, Number }, { Scope })

-- Undo reaches only what was done through this record, so its name counts only within what the record is for.
local function doing_of(scope, about, name)
	--: is(scope, Scope)
	--: is(about, String); is(name, String)
	if not packed.is_text(name) then error("not a name: it isn't UTF-8", 0) end
	local doing = table.concat({ scope.author.program, about, name }, "\0")
	local kept = scope.kept
	return {
		change = function(says, f, ended) return perform(scope, doing, function() return pack_words(scope, says) end, f, ended) end,
		says = function()
			kept.changes:read("doing/" .. doing)
			kept.changes:read("doing/*")
			local back, forth = kept:step(doing, false), kept:step(doing, true)
			return back and words_of(scope, back), forth and words_of(scope, forth)
		end,
		step = function(forth, ended) return step(scope, doing, forth, ended) end,
	}
end
--: is_function(doing_of, { Scope, String, String }, { Doing })

function thing_of(scope, id)
	--: is(scope, Scope)
	--: is(id, String)
	local function things(ids)
		--: is(ids, List(String))
		local list = {}
		--: is(list, List(Thing))
		for i, other in ipairs(ids) do list[i] = thing_of(scope, other) end
		return list
	end
	local function word(field, after)
		--: is(field, String)
		--: is(after, Boolean)
		-- What can't be read now can't be read through words either.
		if field ~= "title" and scope.kept:find(id) and scope.kept:is_known(scope.kept:find(id) or 0) and not inside(scope, id) then
			error("only the title of this can be read here", 0)
		end
		local one = { thing = id, field = field, after = after }
		--: is(one, Word)
		scope.issued.words[one] = { thing = id, field = field, after = after }
		return one
	end
	local thing = {
		id = id,
		text = function(field) return text(scope, id, field) end,
		number = function(field) return number(scope, id, field) end,
		flag = function(field) return flag(scope, id, field) end,
		link = function(field)
			local to = linked_id(scope, read(scope, id, field))
			return to and thing_of(scope, to)
		end,
		links = function(field) return things(links(scope, id, field)) end,
		content = function(field) return content_of(scope, read(scope, id, field)) end,
		parts = function(with_deleted) return things(parts(scope, id, with_deleted)) end,
		is_gone = function() return flag(scope, id, "gone") == true end,
		said = function(field)
			read(scope, id, field)
			local kept, all = scope.kept, {}
			--: is(all, List(Said))
			local thing, name = kept:find(id), kept:name(field)
			if not thing or not name then return all end
			for _, one in ipairs(kept:statements(thing)) do
				local value, made = nil, nil
				if one.field == name then value, made = kept:valid(thing, name, one.source, 0, nil) end
				local change = made and kept:changed(made)
				if value and change then
					all[#all + 1] = { value = packed.plain(value), link = linked_id(scope, value), content = content_of(scope, value), author = { program = change.program, version = change.version } }
				end
			end
			table.sort(all, function(a, b)
				--: is(a, Said)
				--: is(b, Said)
				return a.author.program < b.author.program
			end)
			return all
		end,
		look = function() return look_at(scope, id) end,
		set = function(field, value)
			if value == nil then write(scope, id, field, nil, packed.NOTHING) else write(scope, id, field, nil, packed.value(value)) end
		end,
		set_link = function(field, thing)
			local to = thing and linkable(scope, thing)
			local kept = scope.kept
			if to and field == "of" and kept:is_gone(kept:add(to), nil) then error("what this would be on is deleted", 0) end
			write(scope, id, field, nil, to and packed.link(scope.kept:add(to)) or packed.NOTHING)
		end,
		set_content = function(field, content)
			if not content then return write(scope, id, field, nil, packed.NOTHING) end
			local named, kept, contents = scope.issued.contents[content], scope.kept, scope.shared.contents
			if not named or not contents then error("this is no content of this store", 0) end
			-- What nothing names isn't kept forever. In a change nobody can take it away any more.
			if not kept:is_content(named.hash) and not contents:is_there(named.hash) then error("this content isn't there any more: it was never used", 0) end
			write(scope, id, field, nil, packed.content(named.hash, named.size))
		end,
		unsay = function(field) write(scope, id, field, nil, nil) end,
		add = function(field, thing, at) write(scope, id, field, linkable(scope, thing), packed.value(at)) end,
		take = function(field, thing) write(scope, id, field, linkable(scope, thing), packed.NOTHING) end,
		delete = function() delete(scope, id) end,
		restore = function() restore(scope, id) end,
		before = function(field) return word(field, false) end,
		after = function(field) return word(field, true) end,
		change = function(says, f, ended) return perform(scope, "", function() return pack_words(scope, says) end, f, ended) end,
		doing = function(name) return doing_of(scope, id, name) end,
		was = function(field, before, most) return was(scope, id, field, before or math.huge, most or MOST) end,
		at = function(change) return look_at(scope_at(scope, change), id) end,
		log = function(before, most)
			read(scope, id, "of")
			return log_of(scope, { id }, before or 2 ^ 53, most or MOST)
		end,
		put_back = function(change, field) put_back(scope, id, change, field) end,
	}
	--: is(thing, Thing)
	scope.issued.things[thing] = { scope = scope, id = id }
	return thing
end
--: is_function(thing_of, { Scope, String }, { Thing })

-- Finding -----------------------------------------------------------------------------------------------------------------

-- What a query asks for.
local function asked(scope, query)
	--: is(scope, Scope)
	--: is(query, Query)
	local kept, root, kind, with_parts, links = scope.kept, scope.root, query.kind, query.with_parts == true, {}
	--: is(links, List(found.Link))
	-- Copies, as whoever asked can change theirs later.
	for field, ids in pairs(query.links or {}) do
		local all = type(ids) == "string" and { ids } or ids
		--: is(all, List(String))
		for _, id in ipairs(all) do links[#links + 1] = { field = field, id = id } end
	end
	local words = fold(query.words or ""):match("^ ?(.-) ?$") or ""
	-- One of the links, or, after them, the words: whether this thing by itself has it.
	-- Names that nothing uses yet can be used later, so they're looked up each time.
	local function meets(thing, i, at)
		--: is(thing, Number); is(i, Number)
		--: is(at, Optional(Number))
		local link = links[i]
		if not link then return kept:words(thing, at):find(words, 1, true) ~= nil end
		local name, to = kept:name(link.field), kept:find(link.id)
		if not name or not to then return false end
		local single = kept:heard(thing, name, 0, at)
		if single and packed.linked(single) == to then return true end
		local item = kept:heard(thing, name, to, at)
		return item ~= nil and item ~= packed.NOTHING
	end
	--: is_function(meets, { Number, Number, Optional(Number) }, { Boolean })
	local count = #links + (words ~= "" and 1 or 0)
	local function never() return false end
	--: is_function(never, { Number }, { Optional(Boolean) })
	local function always() return true end
	--: is_function(always, { Number }, { Optional(Boolean) })
	local function trying(thing, at, parts_then)
		--: is(thing, Number)
		--: is(at, Optional(Number))
		--: is(parts_then, Optional(Map(Number, List(Number))))
		if kept:is_gone(thing, at) or root and not inside(scope, kept:id(thing)) then return never end
		if kind then
			local own = kept:kind(thing, at)
			if own == 0 or own ~= kept:name(kind) then return never end
		end
		if count == 0 then return kept:was_there(thing, at) and always or never end
		local missing, of = {}, kept:name("of")
		--: is(missing, List(Number))
		for i = 1, count do if not meets(thing, i, at) then missing[#missing + 1] = i end end
		if #missing == 0 then return always end
		if not with_parts or not of then return never end
		local all, known, next_, last = { thing }, { [thing] = true }, 1, 0
		--: is(all, List(Number))
		--: is(known, Map(Number, Boolean))
		local function look_at(part)
			--: is(part, Number)
			if known[part] or kept:on(part, at) ~= all[next_] or kept:is_gone(part, at) then return end
			all[#all + 1], known[part] = part, true
			for i = #missing, 1, -1 do if meets(part, missing[i] or 0, at) then table.remove(missing, i) end end
		end
		return function(most)
			local whole = all[next_]
			if not whole then return false end
			local found_parts = kept:linking(of, whole, last, most)
			for _, part in ipairs(found_parts) do look_at(part) end
			local reached = found_parts[most]
			if reached then
				last = reached
			else
				for _, part in ipairs(parts_then and parts_then[whole] or {}) do look_at(part) end
				next_, last = next_ + 1, 0
			end
			if #missing == 0 then return true end
			if not all[next_] then return false end
			return nil
		end
	end
	--: is_function(trying, { Number, Optional(Number), Optional(Map(Number, List(Number))) }, { Function({ Number }, { Optional(Boolean) }) })
	return { kind = kind, order = query.order, links = links, with_parts = with_parts, words = words, root = root, trying = trying, meets = meets,
		can_reach = function(thing) return inside(scope, kept:id(thing)) end }
end
--: is_function(asked, { Scope, Query }, { found.Wanted })

function store_of(scope)
	--: is(scope, Scope)
	local kept, root = scope.kept, scope.root
	local function is_here(id)
		--: is(id, String)
		local thing = kept:find(id)
		return thing ~= nil and kept:is_known(thing) and inside(scope, id)
	end
	--: is_function(is_here, { String }, { Boolean })
	return {
		thing = function(id) return is_here(id) and thing_of(scope, id) or nil end,
		receive = function()
			local contents, shared = scope.shared.contents, scope.shared
			if not contents then return nil, "this store was opened without its contents" end
			local incoming, why = contents:begin()
			if not incoming then return nil, why end
			local is_over, trouble = false, nil
			--: is(trouble, Optional(String))
			return {
				write = function(bytes)
					if is_over then return nil, "this is over" end
					local ok, reason = incoming:write(bytes)
					trouble = trouble or reason
					return ok, reason
				end,
				finish = function(done)
					if is_over then error("this is over", 0) end
					is_over = true
					incoming:close()
					-- A part of it is another content.
					if trouble then
						contents:drop(incoming.name)
					end
					shared.take(incoming.name, nil, done, trouble)
				end,
				drop = function()
					if is_over then return end
					is_over = true
					incoming:close()
					contents:drop(incoming.name)
				end,
			}
		end,
		new = function() return thing_of(scope, hash.hex(kept.random(16))) end,
		-- In a smaller store it's another name than outside, or a program could ask what there is.
		named = function(name) return thing_of(scope, hash.hex(hash.sha256((root and "in " .. root .. "\0" or "") .. name)):sub(1, 32)) end,
		change = function(says, f, ended) return perform(scope, "", function() return pack_words(scope, says) end, f, ended) end,
		doing = function(name) return doing_of(scope, root or "", name) end,
		find = function(query)
			return scope.shared.lists:find(asked(scope, query))
		end,
		within = function(thing)
			local id = linkable(scope, thing)
			if not inside(scope, id) then error("this isn't in here", 0) end
			return store_of({ kept = kept, shared = scope.shared, issued = scope.issued, author = scope.author, root = id, at = nil })
		end,
		log = function(before, most) return log_of_store(scope, before or 2 ^ 53, most or MOST) end,
		moment = function(time) return kept:moment(time) end,
		at = function(change)
			local past = scope_at(scope, change)
			return {
				thing = function(id) return is_here(id) and look_at(past, id) or nil end,
				find = function(query) return scope.shared.lists:past(asked(scope, query), change) end,
			}
		end,
		put_back = function(change)
			local things, known = {}, {}
			--: is(things, List(Number))
			--: is(known, Map(Number, Boolean))
			kept:changed_since(change, 2 ^ 53, 2 ^ 31, function(thing)
				--: is(thing, Number)
				if not known[thing] then things[#things + 1], known[thing] = thing, true end
			end)
			for _, thing in ipairs(things) do
				local id = kept:id(thing)
				if inside(scope, id) then put_back(scope, id, change, nil) end
			end
		end,
	}
end
--: is_function(store_of, { Scope }, { Store })

function M.open(options)
	--: is(options, Options)
	local opened, why = kept_things.open({ library = options.library, memory = options.memory, path = options.path, random = options.random, clock = options.clock,
		is_helped = options.helper ~= nil })
	if not opened then return nil, why end
	local kept, things, words, named = opened, weak_map(), weak_map(), weak_map()
	--: is(named, Map(Content, Named))
	--: is(things, Map(Thing, Given))
	--: is(words, Map(Word, Meant))
	local issued = { things = things, words = words, contents = named }
	--: is(issued, Issued)
	local queue = {}
	--: is(queue, List(Waiting))
	local later, helper = options.later or function() end, options.helper
	-- What has to be on the disk, for want of a helper.
	local settling = {}
	--: is(settling, List(Function({}, {})))
	local function is_helped() return helper ~= nil and helper.is_there() end
	--: is_function(is_helped, {}, { Boolean })
	local function tidy() if helper and helper.is_there() then helper.tidy() else later() end end
	local anywhere = nil
	--: is(anywhere, Optional(Scope))
	-- Contents that this process brings in, for want of a helper.
	local contents, jobs, coming = options.contents, {}, 0
	--: is(jobs, List({ step = contents_of_stores.Step, done = Function({ Optional(String), Optional(Number), Optional(String) }, {}) }))
	-- refused: it came to nothing already, which is said later as well.
	local function take(name, path, done, refused)
		--: is(name, String)
		--: is(path, Optional(String))
		--: is(done, Taken)
		--: is(refused, Optional(String))
		local why_not = refused or not contents and "this store was opened without its contents" or nil
		if not contents or why_not then
			jobs[#jobs + 1] = { step = function() return true, nil, nil, why_not end, done = function(_, _, why) done(nil, why) end }
			return later()
		end
		coming = coming + 1
		local function finish(hashed, size, why)
			--: is(hashed, Optional(String)); is(size, Optional(Number)); is(why, Optional(String))
			coming = coming - 1
			kept.changes:tell("taking")
			done(hashed and anywhere and content_of(anywhere, packed.content(hashed, size or 0)) or nil, why)
		end
		local function here()
			jobs[#jobs + 1] = { step = contents:taking(name, path), done = finish }
			later()
		end
		kept.changes:tell("taking")
		if not helper or not helper.is_there() then return here() end
		helper.take(name, path, function(is_done, hashed, size, why) if is_done then finish(hashed, size, why) else here() end end)
	end
	--: is_function(take, { String, Optional(String), Taken, Optional(String) }, {})
	local shared = { kept = kept, lists = found.new(kept, options.memory, options.now_ms, later, tidy), queue = queue, later = later, tidy = tidy, log = options.log,
		contents = contents, take = take }
	--: is(shared, Shared)
	anywhere = { kept = kept, shared = shared, issued = issued, author = PERSON, root = nil, at = nil }
	return {
		person = store_of({ kept = kept, shared = shared, issued = issued, author = PERSON, root = nil, at = nil }),
		for_program = function(author, thing)
			if author.program == "" or author.program:find("\0", 1, true) then error("a program needs a name", 0) end
			if not packed.is_text(author.program .. "\n" .. author.version) then error("not a name: it isn't UTF-8", 0) end
			local given = thing and things[thing]
			if thing and not given then error("this is no thing of this store", 0) end
			-- A copy, so that nobody can change afterwards who is speaking.
			return store_of({ kept = kept, shared = shared, issued = issued, author = { program = author.program, version = author.version }, root = given and given.id, at = nil })
		end,
		notice = function() return kept:notice() end,
		take_in = function(path, done) take(contents and contents:new_name() or "", path, done) end,
		taking = function()
			kept.changes:read("taking")
			return coming
		end,
		path_of = function(content)
			local one = named[content]
			if not one or not contents then error("this is no content of this store", 0) end
			return contents:path(one.hash)
		end,
		work = function(ms)
			local from = options.now_ms()
			-- What somebody did comes first, then what somebody looks at, then what nobody notices.
			local is_free = do_waiting(shared, true)
			-- Lists that wait for being sorted.
			local has_orders = kept:has_orders()
			if not has_orders and helper then helper.tidy() end
			local more, is_locked = shared.lists:work(ms), false
			-- One piece each time, as somebody waits for it, but not for the next picture.
			local job = jobs[1]
			if job then
				local is_done, hashed, size, reason = job.step()
				if is_done then
					table.remove(jobs, 1)
					job.done(hashed, size, reason)
				end
			end
			-- At least a little of it, however long the rest took.
			if not more and is_free and not is_helped() then
				repeat more, is_locked = kept:tidy() until not more or is_locked or options.now_ms() - from >= ms
				if settling[1] and kept:settle() then
					local done = settling
					settling = {}
					for _, one in ipairs(done) do one() end
				end
				if is_locked then more = false end
				is_locked = is_locked or settling[1] ~= nil
			end
			-- What is sorted now can be shown so.
			if more or jobs[1] or shared.lists:work(0) then return 0 end
			return (is_locked or not is_free or not kept:has_orders()) and AGAIN_MS or nil
		end,
		waiting = function()
			kept.changes:read("waiting")
			return #queue
		end,
		settle = function(done)
			if not is_helped() and kept:settle() then return true end
			local function wait()
				settling[#settling + 1] = done
				later()
			end
			if helper and helper.is_there() then helper.settle(function(is_settled) if is_settled then done() else wait() end end) else wait() end
			return false
		end,
		close = function()
			local from, left = options.now_ms(), #queue
			while not do_waiting(shared, false) and options.now_ms() - from < CLOSING_MS do
				if #queue < left then from, left = options.now_ms(), #queue end
			end
			if queue[1] then options.log(#queue .. " changes are lost, as another process was writing all the time") end
			if coming > 0 then options.log(coming .. " contents weren't in yet and are lost") end
			if helper then helper.close() end
			kept:close()
			return #queue
		end,
	}
end
--: is_function(M.open, { Options }, { Optional(Keeper), Optional(String) })

return M
