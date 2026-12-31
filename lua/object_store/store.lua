-- Things that are kept: what a program sees of a store. What it promises, and what can't be changed about it, is in docs/store.md.
--
--   store.open({ library, memory, path, random, clock, now_ms, log }) -> keeper, or nil and why. The first five are those of object_store.store_database.
--     now_ms: a clock of which only differences count; log(message) is told of what goes wrong when nobody waits for it any more;
--     contents: object_store.content_files, or nil for a store without large contents; later(), or nil: called when there is something to do for
--     keeper.work; helper: object_store.store_worker_tasks's, or nil
--   Nothing here takes longer than a moment, so a window can call all of it. What would take longer goes on in keeper.work:
--   lists of very many things, very large changes, and changes while another process is writing. Without a helper that is also where what things say is filed, things
--   are sorted, and now and then the disk is waited for. object_store.open_store opens a store with a helper, and calls `work` itself
-- What is handed on is a record of functions, and nothing leads from it to more than it says: it has no field with the store in it.
-- Whoever is handed one can use all of it. For less, hand on less:
--   keeper: everything, and the only one that says who is speaking
--   store: all things, or a thing with what is on it (within), always in the name of the same author
--   thing: read, changed, its history, and all that it links to. Not what links to it, except its parts
--   look: a thing as it is, or was, to read only. What it links to are looks as well
local c_sqlite = require("c.sqlite")
local contents_of_stores = require("object_store.content_files")
local found = require("object_store.query_results")
local fold = require("unicode.folding")
local hash = require("web.hash")
local kept_things = require("object_store.store_database")
local memories = require("bind.memory")
local packed = require("object_store.record_encoding")
local property = require("search.property")

local M = {}

-- program: "" for a person. version: of the program and of what else decides what it says, such as a model
--: Author = { program = String, version = String }
--: Plain = OneOf(String, Number, Boolean)
-- What the words for a change are made of. A record stands for what a field says before or after the change, and comes from the thing's
-- `before` and `after`. It's looked up when the words are read, so what was erased or thinned out is gone from them, too. A value
-- written into a String isn't
--: DescriptionPart = OneOf(String, { thing = String, field = String, after = Boolean })
-- What one handed-out record may do. root: the thing that a smaller store is about. at: the change after which it's read; nil for now
--: AccessScope = { kept = kept_things.StoreDatabase, shared = SharedState, issued = IssuedRecords, author = Author, root = Optional(String), at = Optional(Number) }
-- The things and words that were handed out here and what each stands for, as anybody can make a table that looks like one, or change it.
--: IssuedObject = { scope = AccessScope, id = String }
--: IssuedDescriptionPart = { thing = String, field = String, after = Boolean }
--: IssuedRecords = { things = Map(StoredObject, IssuedObject), words = Map(DescriptionPart, IssuedDescriptionPart), contents = Map(Content, ContentReference) }
-- Bytes of any size that never change: a picture, a film. hash: SHA-256, as hexadecimal digits. read(at, count) -> bytes from `at` on (from
-- 0), fewer at the end, or nil and why. It waits for the disk, so a window asks for little
--: Content = { hash = String, size = Number, read = Function({ Number, Number }, { Optional(String), Optional(String) }) }
--: ContentReference = { hash = String, size = Number }
-- done(content, why): called later, never at once
-- Bytes that come in pieces. write(bytes) -> true, or nil and why. After finish or drop it's over
--: IncomingContent = { write = Function({ String }, { Optional(Boolean), Optional(String) }), finish = Function({ Function({ Optional(Content), Optional(String) }, {}) }, {}), cancel = Function({}, {}) }

-- content: nil if there's none in this field. parts(with_deleted)
--: ObjectSnapshot = { id = String, text = Function({ String }, { Optional(String) }), number = Function({ String }, { Optional(Number) }), flag = Function({ String }, { Optional(Boolean) }),
--:     content = Function({ String }, { Optional(Content) }),
--:     link = Function({ String }, { Optional(ObjectSnapshot) }), links = Function({ String }, { List(ObjectSnapshot) }), list_child_objects = Function({ Optional(Boolean) }, { List(ObjectSnapshot) }), is_deleted = Function({}, { Boolean }) }
-- What a thing says in one field, as somebody says it. link: an id
--: FieldStatement = { value = Optional(Plain), link = Optional(String), content = Optional(Content), author = Author }
-- One value that a field had, looked up when it's asked for. says: nil if it was somebody else's change and a program is asking.
-- ended: the change that ended it, nil if it's still so
--: PastValue = { value = Function({}, { Optional(Plain) }), link = Function({}, { Optional(String) }), content = Function({}, { Optional(Content) }), author = Author, change = Number, time = Number, says = Optional(String), ended = Optional(Number) }
-- things: the ids of what it wrote to
--: ChangeEntry = { change = Number, time = Number, author = Author, says = Optional(String), list_changed_object_ids = Function({}, { List(String) }) }
-- Called when a change that had to wait was done, or with why it failed
--: CompletionCallback = Function({ Optional(String) }, {})
-- Why undo or redo left a field as it is:
--   changed: It was written again since, or undoing would delete the object although the user has written to it since.
--   deleted: The object was deleted since, or the object that it would be a part of is deleted.
--   moved_out: The object no longer belongs to the limited store.
--   already_reverted: It already has the value from before the change.
--   same_value_by_others: The author's statement was removed, but another author's has the same effect, so nothing looks different.
--: UnrevertedReason = OneOf("changed", "deleted", "moved_out", "already_reverted", "same_value_by_others")
--: UnrevertedField = { id = String, field = String, unreverted_reason = UnrevertedReason }
-- changed: the ids of what looks different now. change: the number of the change that undo itself is; nil if there was nothing to take back. Then
-- nothing is in the history, there is nothing to do again, and the next step is about the change before
--: UndoResult = { changed = List(String), left = List(UnrevertedField), change = Optional(Number) }
-- Called when an undo or redo that had to wait is complete, with an error message or the result.
--: UndoCallback = Function({ Optional(String), Optional(UndoResult) }, {})
-- An undo of its own. says: what going back would take back and going forth would do again. undo, redo
-- -> nil: it waits its turn, and ended(why, back) is called when it was done or failed
--: UndoHistory = { change = Function({ List(DescriptionPart), Function({}, {}), Optional(CompletionCallback) }, { Boolean }), says = Function({}, { Optional(String), Optional(String) }),
--:     undo_last_change = Function({ Optional(UndoCallback) }, { Optional(UndoResult) }), redo_last_change = Function({ Optional(UndoCallback) }, { Optional(UndoResult) }) }
-- The undos of one name on all things, as one: what was done last, to whichever of them, is the next to be taken back.
--: CombinedUndoHistory = { says = Function({}, { Optional(String), Optional(String) }), undo_last_change = Function({ Optional(UndoCallback) }, { Optional(UndoResult) }), redo_last_change = Function({ Optional(UndoCallback) }, { Optional(UndoResult) }) }
--: extends(UndoHistory, CombinedUndoHistory)
-- set: nil says that there is nothing, whatever a program says. unsay takes back what was said, so that what others say counts again.
-- set_content: one that was handed out by this store. Knowing a hash isn't enough
-- delete: with all that is on it. restore: takes that back, with what was deleted by the same change
-- add: at is the place among the others, between those of its neighbors, as text. Added twice, it's there once
-- was, log: newest first, at most `most` from before the change `before`; nil: from now, 100. at: after that change; 0: before all
-- put_back: writes what the field, or all of the thing, said then. It's part of a change, like `set`
--: StoredObject = { id = String, text = Function({ String }, { Optional(String) }), number = Function({ String }, { Optional(Number) }), flag = Function({ String }, { Optional(Boolean) }),
--:     link = Function({ String }, { Optional(StoredObject) }), links = Function({ String }, { List(StoredObject) }), content = Function({ String }, { Optional(Content) }), list_child_objects = Function({ Optional(Boolean) }, { List(StoredObject) }), is_deleted = Function({}, { Boolean }),
--:     list_field_statements = Function({ String }, { List(FieldStatement) }), create_snapshot = Function({}, { ObjectSnapshot }),
--:     set = Function({ String, Optional(Plain) }, {}), set_link = Function({ String, Optional(StoredObject) }, {}), set_content = Function({ String, Optional(Content) }, {}), remove_own_statement = Function({ String }, {}),
--:     add_object_link = Function({ String, StoredObject, String }, {}), remove_link = Function({ String, StoredObject }, {}), delete = Function({}, {}), restore = Function({}, {}),
--:     describe_value_before = Function({ String }, { DescriptionPart }), describe_value_after = Function({ String }, { DescriptionPart }),
--:     change = Function({ List(DescriptionPart), Function({}, {}), Optional(CompletionCallback) }, { Boolean }), get_undo_history = Function({ String }, { UndoHistory }),
--:     list_past_values = Function({ String, Optional(Number), Optional(Number) }, { List(PastValue) }), at = Function({ Number }, { ObjectSnapshot }),
--:     log = Function({ Optional(Number), Optional(Number) }, { List(ChangeEntry) }), restore_state = Function({ Number, Optional(String) }, {}) }
-- links: field -> the id of a thing that it has to link to, or several, all of them. with_parts: what is on it, and on that, counts as
-- its own: each link and condition can be on another part. All of it has to hold. conditions: as everywhere (search.property), about its fields; a number there can be one or a time. A link
-- is no property, and neither are "kind" and "where". The conditions aren't changed any more by whoever hands them in. order: a field, "title" if it isn't there. Numbers come first, then texts, folded, then those without
--: Query = { object_type = Optional(String), links = Optional(Map(String, OneOf(String, List(String)))), with_parts = Optional(Boolean), conditions = Optional(List(property.Condition)), order = Optional(String) }
-- thing(id) -> nil if it isn't in this store. named: the same thing for the same name, at every place; in a smaller store, only its own
-- change(says, f, ended) -> true: all that f writes is one change: all of it or, after an error, nothing. Nothing is written outside of one.
--   False: it goes on in keeper.work, before all later ones, and then ended() is called, or ended(why) if it failed. Because
--     another process is writing, and still was after a moment. f runs as soon as nobody else writes, so f reads what it needs itself
--     or it takes long. f stands still in the middle, at something that it writes, and goes on later. Until all of it is stored, everybody else sees
--       everything as it was before
-- receive() -> where the bytes of a new content go, or nil and why
-- moment(time) -> the last change until then. at(change).find looks at how everything was. put_back: all that changed since
--: PastStore = { find_object = Function({ String }, { Optional(ObjectSnapshot) }), find_objects = Function({ Query }, { found.QueryResult }) }
--: Store = { create_incoming_content = Function({}, { Optional(IncomingContent), Optional(String) }), find_object = Function({ String }, { Optional(StoredObject) }), create_object = Function({}, { StoredObject }), get_named_object = Function({ String }, { StoredObject }),
--:     change = Function({ List(DescriptionPart), Function({}, {}), Optional(CompletionCallback) }, { Boolean }), get_undo_history = Function({ String }, { UndoHistory }), get_combined_undo_history = Function({ String }, { CombinedUndoHistory }), find_objects = Function({ Query }, { found.QueryResult }),
--:     create_limited_store = Function({ StoredObject }, { Store }), log = Function({ Optional(Number), Optional(Number) }, { List(ChangeEntry) }), find_last_change_until = Function({ Number }, { Number }),
--:     at = Function({ Number }, { PastStore }), restore_objects = Function({ Number }, {}) }
-- person: the store as the person at the device has it. for_program(author, thing): what a program is handed, all of it or a thing with
-- what's on it. notice() -> whether another process changed something, and tells who reads it; before each picture, and now and then
-- without one. work(ms) -> after how many ms it should be called again, or nil if there is no more: goes on for about
-- so long with what isn't done yet. waiting() -> how many changes aren't stored yet, and whether the first of them is under way: how many values it has
-- written, and of how many, if that's known. Without that, something else is storing.
-- erase(things, says, ended): removes them for good, with all that is on them, everything that was ever said about them, and the contents that nothing else has named. It can't be taken back, so
-- whoever calls it asks the person first, or does what a rule of theirs says. As with `change`, false: it goes on later. The file doesn't have it any more a moment after that
-- take_in(path, done): makes a content of a file, as it is now; the file stays. taking() -> how many contents aren't in yet; closing
-- loses them. path_of(content) -> its file, to open it with sys.open_picture and so on; nobody may write to it. settle(done) ->
-- whether all of it would survive a power cut now; if not, done() is called as soon as it would. close() stores the changes that still
-- wait -> how many are lost, as another process was writing for some seconds without a pause
--: StoreManager = { user_store = Store, create_program_store = Function({ Author, Optional(StoredObject) }, { Store }), detect_external_changes = Function({}, { Boolean }), process_pending_work = Function({ Number }, { Optional(Number) }),
--:     import_file = Function({ String, Function({ Optional(Content), Optional(String) }, {}) }, {}), get_pending_import_count = Function({}, { Number }), get_content_path = Function({ Content }, { String }),
--:     erase_objects = Function({ List(StoredObject), List(DescriptionPart), Optional(CompletionCallback) }, { Boolean }), get_pending_change_count = Function({}, { Number, Optional(Number), Optional(Number) }), sync = Function({ Function({}, {}) }, { Boolean }), close = Function({}, { Number }) }
--: StoreOptions = { library = c_sqlite.Library, memory = memories.Memory, path = String, random_bytes = Function({ Number }, { String }), now_unix_seconds = Function({}, { Number }),
--:     content_files = Optional(contents_of_stores.ContentFiles), now_ms = Function({}, { Number }), log = Function({ String }, {}), schedule_processing = Optional(Function({}, {})), store_worker = Optional(StoreWorker) }
-- Another process, which does for this one what takes long. tidy(): there may be something. settle(done): calls done() once all that was
-- written until now is on the disk. is_there() -> false once it has ended; then this process does it. What it was asked, too: done(false)
-- take(name, path, done): contents:taking there; done(true, hash, size, why)
--: StoreWorker = { store_content = Function({ String, Optional(String), Function({ Boolean, Optional(String), Optional(Number), Optional(String) }, {}) }, {}),
--:     notify_pending_work = Function({}, {}), sync = Function({ Function({ Boolean }, {}) }, {}), is_running = Function({}, { Boolean }), close = Function({}, {}) }
-- A change that waits. run(is_again, ms) -> whether it was done. ms: when it should stand still if it isn't
--: QueuedChange = { run = Function({ Boolean, Number }, { Boolean }), ended = CompletionCallback }
-- What all that is handed out by one keeper shares. queue: the changes that wait, the first one first
-- done: tells that something was written
--: SharedState = { kept = kept_things.StoreDatabase, now_ms = Function({}, { Number }), lists = found.ObjectLists, queue = List(QueuedChange), later = Function({}, {}), tidy = Function({}, {}), log = Function({ String }, {}),
--:     contents = Optional(contents_of_stores.ContentFiles), take = Function({ String, Optional(String), Function({ Optional(Content), Optional(String) }, {}), Optional(String) }, {}) }

local PERSON = { program = "", version = "" }
--: is(PERSON, Author)

-- So deep can parts be on parts.
local DEEP = 100
-- So many characters of a value are quoted in the words of a change.
local QUOTED = 60
local MOST = 100
-- How long closing waits for another process, for the sake of changes that aren't stored yet.
local CLOSING_MS = 5000
-- A change may take so long at once. What takes longer goes on in keeper.work. A test makes it small.
M.AMOUNTS = { change_ms = 30 }
local AMOUNTS = M.AMOUNTS
-- How often who shows how far a change is, is told of it.
local TOLD_MS = 100
-- How long until what another process is in the way of, or has to do first, is tried again.
local AGAIN_MS = 20

-- Reading -----------------------------------------------------------------------------------------------------------------

-- 0 for a person; nil for a program that never said anything.
local function source_of(scope)
	--: is(scope, AccessScope)
	--: returns(Optional(Number))
	if scope.author.program == "" then return 0 end
	return scope.kept:find_name_number(scope.author.program)
end

local function inside(scope, id)
	--: is(scope, AccessScope)
	--: is(id, String)
	--: returns(Boolean)
	local root = scope.root
	if not root or id == root then return true end
	local kept = scope.kept
	local thing, top = kept:find_object_number(id), kept:find_object_number(root)
	for _ = 1, DEEP do
		thing = thing and kept:get_parent(thing, nil)
		if not thing then return false end
		if thing == top then return true end
	end
	return false
end

-- What is heard in a field, packed.
local function read(scope, id, field)
	--: is(scope, AccessScope)
	--: is(id, String); is(field, String)
	--: returns(Optional(String))
	local kept = scope.kept
	-- Whoever changes much reads much first.
	kept:pause_if_due()
	kept.changes:record_read(id)
	if field ~= "title" and not inside(scope, id) then error("only the title of this can be read here", 0) end
	local thing, name = kept:find_object_number(id), kept:find_name_number(field)
	if not thing or not name then return nil end
	return (kept:get_effective_value(thing, name, 0, scope.at))
end

local function plain(scope, id, field)
	--: is(scope, AccessScope)
	--: is(id, String); is(field, String)
	--: returns(Optional(Plain))
	local value = read(scope, id, field)
	return value and packed.decode_plain_value(value)
end

local function text(scope, id, field)
	--: is(scope, AccessScope)
	--: is(id, String); is(field, String)
	--: returns(Optional(String))
	local value = plain(scope, id, field)
	if type(value) == "string" then return value end
	return nil
end

local function number(scope, id, field)
	--: is(scope, AccessScope)
	--: is(id, String); is(field, String)
	--: returns(Optional(Number))
	local value = plain(scope, id, field)
	if type(value) == "number" then return value end
	return nil
end

local function flag(scope, id, field)
	--: is(scope, AccessScope)
	--: is(id, String); is(field, String)
	--: returns(Optional(Boolean))
	local value = plain(scope, id, field)
	if type(value) == "boolean" then return value end
	return nil
end

local function linked_id(scope, value)
	--: is(scope, AccessScope)
	--: is(value, Optional(String))
	--: returns(Optional(String))
	local thing = value and packed.decode_link(value)
	return thing and scope.kept:get_object_id(thing)
end

local function content_of(scope, value)
	--: is(scope, AccessScope)
	--: is(value, Optional(String))
	--: returns(Optional(Content))
	if not value then return nil end
	local hashed, size = packed.decode_content_reference(value)
	local contents = scope.shared.contents
	if not hashed then return nil end
	local content = { hash = hash.hex_from_bytes(hashed), size = size, read = function(at, count)
			--: is(at, Number); is(count, Number)
			if not contents then return nil, "this store was opened without its contents" end
			return contents:read_content(hashed, at, count)
		end }
	--: is(content, Content)
	scope.issued.contents[content] = { hash = hashed, size = size }
	return content
end

-- The ids of a set, in their order.
local function links(scope, id, field)
	--: is(scope, AccessScope)
	--: is(id, String); is(field, String)
	--: returns(List(String))
	read(scope, id, field)
	local kept, ids, places = scope.kept, {}, {}
	--: is(ids, List(String))
	--: is(places, Map(String, String))
	local thing, name = kept:find_object_number(id), kept:find_name_number(field)
	if not thing or not name then return ids end
	for _, one in ipairs(kept:list_set_items(thing, name, scope.at)) do
		local item = kept:get_object_id(one.item_number)
		ids[#ids + 1], places[item] = item, one.position_key
	end
	table.sort(ids, function(a, b)
		--: is(a, String)
		--: is(b, String)
		if places[a] == places[b] then return a < b end
		return (places[a] or "") < (places[b] or "")
	end)
	return ids
end

-- What is on it, by their ids.
local function parts(scope, id, with_deleted)
	--: is(scope, AccessScope)
	--: is(id, String)
	--: is(with_deleted, Optional(Boolean))
	--: returns(List(String))
	read(scope, id, "of")
	local kept, at, ids, known = scope.kept, scope.at, {}, {}
	--: is(ids, List(String))
	--: is(known, Map(Number, Boolean))
	kept.changes:record_read("parts/" .. id)
	local thing, of = kept:find_object_number(id), kept:find_name_number("of")
	if not thing or not of then return ids end
	local function add(part)
		--: is(part, Number)
		--: returns()
		if known[part] then return end
		known[part] = true
		local value = kept:get_effective_value(part, of, 0, at)
		if value and packed.decode_link(value) == thing and (with_deleted or not kept:is_deleted(part, at)) then ids[#ids + 1] = kept:get_object_id(part) end
	end
	for _, part in ipairs(kept:list_linking_objects(of, thing, 0, 2 ^ 31)) do add(part) end
	-- What was on it then and isn't any more has changed since.
	if at then kept:for_each_changed_object(at, 2 ^ 53, 2 ^ 31, add) end
	table.sort(ids)
	return ids
end

-- Words -------------------------------------------------------------------------------------------------------------------

-- 0, a length and a text; 1 or 2, a thing and a field: what it says before or after the change; 3 and a change: that one's words.
local function pack_words(scope, says)
	--: is(scope, AccessScope)
	--: is(says, List(DescriptionPart))
	--: returns(String)
	local kept, out = scope.kept, {}
	--: is(out, List(String))
	for i, word in ipairs(says) do
		if type(word) == "string" then
			if not packed.is_utf8(word) then error("not words: they aren't UTF-8", 0) end
			out[i] = "\0" .. packed.encode_leb128(#word) .. word
		else
			local meant = scope.issued.words[word]
			if not meant then error("words come from the `before` and `after` of a thing", 0) end
			out[i] = (meant.after and "\2" or "\1") .. packed.encode_leb128(kept:ensure_object_number(meant.thing)) .. packed.encode_leb128(kept:ensure_name_number(meant.field))
		end
	end
	return table.concat(out)
end

-- A value as it's quoted in words, which are one line: a title fits, a text only begins.
local function short(value)
	--: is(value, String)
	--: returns(String)
	-- As a character has at most 4 bytes, that's enough to see whether there are more.
	local text = kept_things.truncate_text(value, QUOTED * 8):gsub("%s+", " ")
	local at, count = 1, 0
	while at <= #text do
		if count == QUOTED then return text:sub(1, at - 1) .. "…" end
		count, at = count + 1, at + 1
		while (text:byte(at) or 0) >= 128 and (text:byte(at) or 0) < 192 do at = at + 1 end
	end
	return #value > QUOTED * 8 and text .. "…" or text
end

local function words_of(scope, n)
	--: is(scope, AccessScope)
	--: is(n, Number)
	--: returns(Optional(String))
	local kept, said = scope.kept, {}
	--: is(said, List(String))
	local change = kept:get_change(n)
	if not change then return nil end
	-- A program reads what it said itself, as others say more than it may know.
	if scope.author.program ~= "" and change.program_name ~= scope.author.program then return nil end
	local says, at = change.encoded_description, 1
	while at <= #says do
		local kind, thing, field = says:byte(at), 0, 0
		at = at + 1
		thing, at = packed.decode_leb128(says, at)
		if kind == 0 then
			said[#said + 1] = says:sub(at, at + thing - 1)
			at = at + thing
		elseif kind == 3 then
			said[#said + 1] = words_of(scope, thing) or "…"
		else
			field, at = packed.decode_leb128(says, at)
			local value = nil
			--: is(value, Optional(String))
			-- What was in reach when it was written may not be any more.
			if kept:get_name(field) == "title" or inside(scope, kept:get_object_id(thing)) then value = kept:get_effective_value(thing, field, 0, kind == 2 and n or n - 1) end
			local shown = value and packed.decode_plain_value(value)
			said[#said + 1] = shown ~= nil and short(tostring(shown)) or "…"
		end
	end
	return table.concat(said)
end

-- History -----------------------------------------------------------------------------------------------------------------

local function entry_of(scope, n)
	--: is(scope, AccessScope)
	--: is(n, Number)
	--: returns(Optional(ChangeEntry))
	local change = scope.kept:get_change(n)
	if not change then return nil end
	local wrote = change.encoded_addresses
	return { change = n, time = change.made_at_unix_seconds, author = { program = change.program_name, version = change.program_version }, says = words_of(scope, n),
		list_changed_object_ids = function()
			local ids, known = {}, {}
			--: is(ids, List(String))
			--: is(known, Map(Number, Boolean))
			packed.for_each_address(wrote, function(thing)
				--: is(thing, Number)
				if known[thing] then return end
				known[thing] = true
				local id = scope.kept:get_object_id(thing)
				if inside(scope, id) then ids[#ids + 1] = id end
			end)
			return ids
		end }
end

-- The last changes to some things, from their own past, so that a long history of others costs nothing.
local function log_of(scope, ids, before, most)
	--: is(scope, AccessScope)
	--: is(ids, List(String))
	--: is(before, Number); is(most, Number)
	--: returns(List(ChangeEntry))
	local kept, known, numbers, list = scope.kept, {}, {}, {}
	--: is(known, Map(Number, Boolean))
	--: is(numbers, List(Number))
	--: is(list, List(ChangeEntry))
	local function add(n)
		--: is(n, Optional(Number))
		--: returns()
		if n and n < before and not known[n] then numbers[#numbers + 1], known[n] = n, true end
	end
	for _, id in ipairs(ids) do
		kept.changes:record_read(id)
		local thing = kept:find_object_number(id)
		for _, address in ipairs(thing and kept:list_statement_addresses(thing, nil) or {}) do
			for _, one in ipairs(kept:list_statement_periods(address, before, most)) do
				add(one.began_by_change)
				add(one.ended_by_change)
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
	--: is(scope, AccessScope)
	--: is(root, String)
	--: returns(List(String))
	local kept, ids, known = scope.kept, { root }, { [root] = true }
	--: is(known, Map(String, Boolean))
	local of, i = kept:find_name_number("of"), 1
	while ids[i] do
		local id = ids[i] or ""
		kept.changes:record_read("parts/" .. id)
		local thing = kept:find_object_number(id)
		for _, part in ipairs(thing and of and kept:list_linking_objects(of, thing, 0, 2 ^ 31) or {}) do
			local other = kept:get_object_id(part)
			local value = kept:get_effective_value(part, of or 0, 0, nil)
			if not known[other] and value and packed.decode_link(value) == thing then ids[#ids + 1], known[other] = other, true end
		end
		i = i + 1
	end
	return ids
end

local function log_of_store(scope, before, most)
	--: is(scope, AccessScope)
	--: is(before, Number); is(most, Number)
	--: returns(List(ChangeEntry))
	if scope.root then return log_of(scope, all_inside(scope, scope.root), before, most) end
	scope.kept.changes:record_read("*")
	local list, n = {}, math.min(before - 1, scope.kept:get_last_change_number())
	--: is(list, List(ChangeEntry))
	while n > 0 and #list < most do
		list[#list + 1] = entry_of(scope, n)
		n = n - 1
	end
	return list
end

local function was(scope, id, field, before, most)
	--: is(scope, AccessScope)
	--: is(id, String); is(field, String)
	--: is(before, Number); is(most, Number)
	--: returns(List(PastValue))
	read(scope, id, field)
	local kept, all, list = scope.kept, {}, {}
	--: is(all, List(PastValue))
	--: is(list, List(PastValue))
	local thing, name = kept:find_object_number(id), kept:find_name_number(field)
	if not thing or not name then return list end
	for _, address in ipairs(kept:list_statement_addresses(thing, name)) do
		if address.item == 0 then
			for _, one in ipairs(kept:list_statement_periods(address, before, most)) do
				local made, change = one.began_by_change, kept:get_change(one.began_by_change)
				local function value() return (kept:get_statement_value(thing, name, address.source, 0, made)) end
				if change then
					local entry = { value = function()
							local bytes = value()
							return bytes and packed.decode_plain_value(bytes)
						end, link = function() return linked_id(scope, value()) end, content = function() return content_of(scope, value()) end,
						author = { program = change.program_name, version = change.program_version }, change = made, time = change.made_at_unix_seconds, says = words_of(scope, made), ended = one.ended_by_change }
					--: is(entry, PastValue)
					all[#all + 1] = entry
				end
			end
		end
	end
	table.sort(all, function(a, b)
		--: is(a, PastValue)
		--: is(b, PastValue)
		return a.change > b.change
	end)
	for i = 1, math.min(#all, most) do list[i] = all[i] end
	return list
end

-- Writing -----------------------------------------------------------------------------------------------------------------

-- Who is changing something in each open store.
local writing = weak_map()
--: is(writing, Map(kept_things.StoreDatabase, Author))

-- Whether something was there and isn't any more: deleted, or what made it was taken back.
local function is_lost(kept, thing)
	--: is(kept, kept_things.StoreDatabase)
	--: is(thing, Number)
	--: returns(Boolean)
	return kept:is_deleted(thing, nil) or kept:was_ever_changed(thing) and not kept:had_statements(thing, nil)
end

local function write(scope, id, field, item, value)
	--: is(scope, AccessScope)
	--: is(id, String); is(field, String)
	--: is(item, Optional(String))
	--: is(value, Optional(String))
	--: returns()
	local kept, root = scope.kept, scope.root
	local author = writing[kept]
	if not author then error("nothing is written outside of a change", 0) end
	if author ~= scope.author then error("this change belongs to a different author", 0) end
	local thing = kept:ensure_object_number(id)
	local source = scope.author.program == "" and 0 or kept:ensure_name_number(scope.author.program)
	if root and not inside(scope, id) then
		-- Neither what others said something about nor what they only link to until now.
		if not kept:is_new_in_change(thing) then error("this can't be changed here", 0) end
		if is_lost(kept, kept:ensure_object_number(root)) then error("what this would be on is deleted", 0) end
		-- What is made in a smaller store belongs to its thing.
		kept:write_statement(thing, kept:ensure_name_number("of"), source, 0, packed.encode_link(kept:ensure_object_number(root)))
	end
	-- Else a program could move what is in a smaller store to somewhere else, or something else into it.
	if root and field == "of" then
		local to = value and packed.decode_link(value)
		if id == root or item or not to or not inside(scope, kept:get_object_id(to)) then error("this can't be moved out of here", 0) end
	end
	kept:write_statement(thing, kept:ensure_name_number(field), source, item and kept:ensure_object_number(item) or 0, value)
end

-- With all that is on it, but not again what is deleted already: so `restore` knows what went at once.
local function delete(scope, id)
	--: is(scope, AccessScope)
	--: is(id, String)
	--: returns()
	local kept, went = scope.kept, nil
	--: is(went, Optional(Number))
	for i, other in ipairs(all_inside(scope, id)) do
		local thing, gone = kept:find_object_number(other), kept:find_name_number("gone")
		local value, when = nil, 0
		--: is(value, Optional(String))
		if thing and gone then value, when = kept:get_effective_value(thing, gone, 0, nil) end
		if i == 1 and value == "t" then went = when end
		-- Who deletes what is deleted already says it of all that went with it, or not all of it would come back.
		if i == 1 or value ~= "t" or when == went then write(scope, other, "gone", nil, packed.encode_value(true)) end
	end
end

local function restore(scope, id)
	--: is(scope, AccessScope)
	--: is(id, String)
	--: returns()
	if flag(scope, id, "gone") ~= true then return end
	local kept, thing, gone, source = scope.kept, scope.kept:find_object_number(id), scope.kept:find_name_number("gone"), source_of(scope)
	if not thing or not gone then return end
	local _, made = kept:get_effective_value(thing, gone, 0, nil)
	local on, all, is_circle = kept:get_parent(thing, nil), all_inside(scope, id), false
	-- Things can be on each other in a circle, and then come back together.
	for _, other in ipairs(all) do is_circle = is_circle or kept:find_object_number(other) == on end
	if on and not is_circle and is_lost(kept, on) then error("what this is on is deleted", 0) end
	for _, other in ipairs(all) do
		local part = kept:find_object_number(other) or 0
		local value, when = kept:get_effective_value(part, gone, 0, nil)
		if value == "t" and when == made then
			if source and kept:get_statement_value(part, gone, source, 0, nil) then write(scope, other, "gone", nil, nil) end
			-- Somebody else said it.
			if kept:is_deleted(part, nil) then write(scope, other, "gone", nil, packed.ENCODED_NULL) end
		end
	end
end

-- The id of a thing that somebody hands in to link to it. A link gives whoever has this one what is behind it, so it has to be one that
-- they could have themselves: from the same store and in the same name. An id that somebody only knows isn't.
local function linkable(scope, thing)
	--: is(scope, AccessScope)
	--: is(thing, StoredObject)
	--: returns(String)
	local given = scope.issued.things[thing]
	if not given then error("this is no thing of this store", 0) end
	local other = given.scope
	if other.author ~= scope.author or other.root and other.root ~= scope.root then error("this is a thing of another store than this one", 0) end
	return given.id
end

-- Changes that wait their turn go first, so that they come in the order in which they were made. is_again: they don't wait for the
-- other process, not even a moment. ms: for about how long. -> whether none is left
local function do_waiting(shared, is_again, ms)
	--: is(shared, SharedState)
	--: is(is_again, Boolean)
	--: is(ms, Number)
	--: returns(Boolean)
	local from = shared.now_ms()
	while shared.queue[1] and not writing[shared.kept] do
		local first = shared.queue[1]
		if not first.run(is_again, ms) or shared.now_ms() - from >= ms then break end
	end
	return #shared.queue == 0
end

-- ended: called only if it isn't done at once. -> whether it is
local function perform(scope, doing, says, f, ended)
	--: is(scope, AccessScope)
	--: is(doing, String)
	--: is(says, Function({}, { String }))
	--: is(f, Function({}, {}))
	--: is(ended, Optional(CompletionCallback))
	--: returns(Boolean)
	local kept, shared = scope.kept, scope.shared
	if writing[kept] then error("a change inside of a change", 0) end
	local making = { encoded_description = "", program_name = scope.author.program, program_version = scope.author.version, undo_name = doing }
	--: is(making, kept_things.NewChange)
	local is_begun = false
	-- -> "done", "waiting", or nil and why it failed
	local function try(is_again, ms)
		--: is(is_again, Boolean)
		--: is(ms, Number)
		--: returns(Optional(String), Optional(String))
		local worked, result_or_why = pcall(function()
			local is_done
			if is_begun then
				writing[kept] = scope.author
				is_done = kept:continue_change(ms)
			else
				is_done = kept:make_change(making, function()
					writing[kept], is_begun = scope.author, true
					f()
					making.encoded_description = says()
				end, { has_waited = is_again, max_run_ms = ms })
			end
			return is_done and "done" or "waiting"
		end)
		writing[kept] = nil
		shared.lists:restore_lists_after_change()
		if not worked then return nil, result_or_why end
		return result_or_why, nil
	end
	-- What is under way already is for `work`.
	if not kept.pausable_change and do_waiting(shared, true, AMOUNTS.change_ms) then
		local result, why = try(false, AMOUNTS.change_ms)
		if result == "done" then
			shared.tidy()
			return true
		end
		if not result then error(why or "", 0) end
	end
	local waiting = { ended = ended or function() end, run = function(is_again, ms)
			--: is(is_again, Boolean)
			--: is(ms, Number)
			local result, why = try(is_again, ms)
			if result == "waiting" then return false end
			table.remove(shared.queue, 1)
			shared.tidy()
			kept.changes:notify_readers("waiting")
			if ended then ended(why) elseif why then shared.log("a change that had to wait failed: " .. why) end
			return true
		end }
	--: is(waiting, QueuedChange)
	shared.queue[#shared.queue + 1] = waiting
	kept.changes:notify_readers("waiting")
	shared.later()
	return false
end

-- What undo finds at an address
--: UndoTarget = { value = Optional(String), when = Optional(Number), is_as_left = Boolean, wanted = Optional(String), wanted_when = Optional(Number) }

-- What a change made that is to be taken back is only there because of it. So it goes, unless a person has written on it since, or on what is
-- on it. What programs said about it, and put on it, goes with it. -> for each thing: "keep", or "delete": it goes with all that is on it;
-- nil: nothing else is said about it, so what was said about it can be unsaid.
-- made: those things. is_ours(address, value, made): whether that change wrote it, and nobody else since
--: ObjectFate = OneOf("keep", "delete")
--: ObjectFates = Map(Number, ObjectFate)
local function fates_of(scope, made, is_ours)
	--: is(scope, AccessScope)
	--: is(made, Map(Number, Boolean))
	--: is(is_ours, Function({ packed.StatementAddress, String, Number }, { Boolean }))
	--: returns(ObjectFates)
	local kept, source, fates = scope.kept, source_of(scope), {}
	--: is(fates, ObjectFates)
	local of = kept:find_name_number("of")
	-- What others said about this one thing.
	local function said_of(thing)
		--: is(thing, Number)
		--: returns(Optional(ObjectFate))
		local found_fate = nil
		--: is(found_fate, Optional(ObjectFate))
		for _, address in ipairs(kept:list_statement_addresses(thing, nil)) do
			local value, when = kept:get_statement_value(thing, address.field, address.source, address.item, nil)
			if value and when and not is_ours(address, value, when) then
				if address.source == 0 or address.source == source then return "keep" end
				found_fate = "delete"
			end
		end
		return found_fate
	end
	-- The outermost of the things around it that were made as well.
	local function top_of(from)
		--: is(from, Number)
		--: returns(Number)
		local thing = from
		for _ = 1, DEEP do
			local on = kept:get_parent(thing, nil)
			if not on or not made[on] or on == from then break end
			thing = on
		end
		return thing
	end
	for thing in pairs(made) do
		kept:pause_if_due()
		local fate, top = said_of(thing), top_of(thing)
		for _, part in ipairs(of and kept:list_linking_objects(of, thing, 0, 2 ^ 31) or {}) do
			if not made[part] and kept:get_parent(part, nil) == thing then
				fate = fate or "delete"
				for _, other in ipairs(all_inside(scope, kept:get_object_id(part))) do
					if said_of(kept:find_object_number(other) or 0) == "keep" then fate = "keep" end
				end
			end
		end
		if fate and fates[top] ~= "keep" then fates[top] = fate end
	end
	local all = {}
	--: is(all, ObjectFates)
	for thing in pairs(made) do
		local fate = fates[top_of(thing)]
		if fate then all[thing] = fate end
	end
	return all
end

-- Takes back what the change n wrote, inside of another change. What was written there since stays, as does what is deleted now.
local function take_back(scope, n, wrote, back)
	--: is(scope, AccessScope)
	--: is(n, Number)
	--: is(wrote, String)
	--: is(back, UndoResult)
	--: returns()
	local kept = scope.kept
	local of, gone = kept:find_name_number("of"), kept:find_name_number("gone")
	local known = {}
	--: is(known, Map(String, Boolean))
	local function note_changed(thing)
		--: is(thing, Number)
		--: returns()
		local id = kept:get_object_id(thing)
		if known[id] then return end
		known[id], back.changed[#back.changed + 1] = true, id
	end
	local function note_left(thing, field, reason)
		--: is(thing, Number); is(field, Number)
		--: is(reason, UnrevertedReason)
		--: returns()
		local id = kept:get_object_id(thing)
		local key = id .. field .. reason
		if known[key] then return end
		local one = { id = id, field = kept:get_name(field), unreverted_reason = reason }
		--: is(one, UnrevertedField)
		known[key], back.left[#back.left + 1] = true, one
	end
	-- Whether what is said there now is still what that change left there, and nobody has said it again.
	local function is_ours(address, value, made)
		--: is(address, packed.StatementAddress)
		--: is(value, String); is(made, Number)
		--: returns(Boolean)
		if made == n then return true end
		local then_, when = kept:get_statement_value(address.thing, address.field, address.source, address.item, n)
		return then_ ~= nil and then_ == value and when ~= nil and kept:find_original_change(address, value, made) == kept:find_original_change(address, then_, when)
	end
	local function is_as_left(address)
		--: is(address, packed.StatementAddress)
		--: returns(Boolean)
		local value, made = kept:get_statement_value(address.thing, address.field, address.source, address.item, nil)
		if value and made then return is_ours(address, value, made) end
		return kept:get_statement_value(address.thing, address.field, address.source, address.item, n) == nil
	end
	-- What is said there now, whether that's as this change left it, and what was said before it: a value and when it was written.
	local function look(address)
		--: is(address, packed.StatementAddress)
		--: returns(UndoTarget)
		local value, when = kept:get_statement_value(address.thing, address.field, address.source, address.item, nil)
		local wanted, wanted_when = kept:get_statement_value(address.thing, address.field, address.source, address.item, n - 1)
		local found_there = { value = value, when = when, is_as_left = is_as_left(address), wanted = wanted, wanted_when = wanted_when }
		--: is(found_there, UndoTarget)
		return found_there
	end
	-- Asked twice, and each time it costs as much as writing. Only for whole things, so by the thing and who says it.
	local of_gone, of_on = {}, {}
	--: is(of_gone, Map(Number, UndoTarget))
	--: is(of_on, Map(Number, UndoTarget))
	local function place_of(address)
		--: is(address, packed.StatementAddress)
		--: returns(Number)
		return address.source * 2 ^ 32 + address.thing
	end
	-- Before anything is taken back, as each of these can be a part of it.
	-- fixed: why nothing of a thing is taken back. made: what is only there since. here: what is there and not deleted. returns: what is deleted
	-- or not there, and then won't be; goes: the other way round. moves: what it will be on, 0 for nothing
	local fixed, made, here, returns, goes, moves, seen, count = {}, {}, {}, {}, {}, {}, {}, 0
	--: is(fixed, Map(Number, UnrevertedReason))
	--: is(made, Map(Number, Boolean))
	--: is(here, Map(Number, Boolean))
	--: is(returns, Map(Number, Boolean))
	--: is(goes, Map(Number, Boolean))
	--: is(moves, Map(Number, Number))
	--: is(seen, Map(Number, Boolean))
	packed.for_each_address(wrote, function(thing, field, source, item)
		--: is(thing, Number); is(field, Number); is(source, Number); is(item, Number)
		kept:pause_if_due()
		count = count + 1
		if not seen[thing] then
			seen[thing] = true
			local was_there = kept:had_statements(thing, n - 1)
			local is_there = kept:had_statements(thing, nil)
			here[thing] = is_there and not kept:is_deleted(thing, nil)
			if is_there and not inside(scope, kept:get_object_id(thing)) then
				fixed[thing] = "moved_out"
			elseif here[thing] and not was_there then
				made[thing] = true
			elseif not is_there and was_there then
				returns[thing] = true
			end
		end
		if item ~= 0 or field ~= of and field ~= gone or fixed[thing] then return end
		local address = { thing = thing, field = field, source = source, item = item }
		--: is(address, packed.StatementAddress)
		local there = look(address)
		local list = field == of and of_on or of_gone
		list[place_of(address)] = there
		if not there.is_as_left then return end
		local wanted = there.wanted
		if field == of then
			moves[thing] = wanted and packed.decode_link(wanted) or 0
		elseif wanted ~= "t" then
			returns[thing] = returns[thing] or not here[thing]
		elseif here[thing] then
			goes[thing] = true
		end
	end)
	kept:set_expected_value_count(count)
	-- Whether a thing will be there and not deleted. depth: things can be on each other in a circle
	local function will_be(thing, depth)
		--: is(thing, Number); is(depth, Number)
		--: returns(Boolean)
		local is_here = here[thing]
		if is_here == nil then is_here = not is_lost(kept, thing) end
		if goes[thing] or fixed[thing] == "deleted" or not (is_here or returns[thing]) then return false end
		if not returns[thing] or depth > DEEP then return true end
		local on = moves[thing] or kept:get_parent(thing, nil) or 0
		return on == 0 or will_be(on, depth + 1)
	end
	for thing in pairs(seen) do
		kept:pause_if_due()
		local on = moves[thing] or 0
		-- What is deleted stays as it is, and nothing comes back to where it would be on something deleted.
		if not fixed[thing] and (not here[thing] and not returns[thing] or returns[thing] and not will_be(thing, 0)
			or on ~= 0 and not made[thing] and not goes[thing] and not will_be(on, 0)) then
			fixed[thing] = "deleted"
		end
	end
	local fates = fates_of(scope, made, function(address, value, when)
		if when == n then return true end
		-- What was put on something since may be older than that change.
		local _, then_ = kept:get_statement_value(address.thing, address.field, address.source, address.item, n)
		return then_ == n and is_ours(address, value, when)
	end)
	-- What nothing is said about any more doesn't tell by which change.
	local unsaid, is_told = {}, {}
	--: is(unsaid, Map(String, Boolean))
	-- By place_of: that something is deleted, and that was dealt with. An address can have been written twice.
	--: is(is_told, Map(Number, Boolean))
	packed.for_each_address(wrote, function(thing, field, source, item)
		--: is(thing, Number); is(field, Number); is(source, Number); is(item, Number)
		local why = fixed[thing]
		if why then
			-- That somebody deleted it can be taken back also if somebody else did it before, and it stays deleted.
			local place = source * 2 ^ 32 + thing
			if field == gone and is_told[place] then return end
			local there = field == gone and of_gone[place]
			if why ~= "deleted" or not there or not there.is_as_left or there.wanted ~= "t" then return note_left(thing, field, why) end
		end
		if fates[thing] == "keep" then return note_left(thing, field, "changed") end
		if fates[thing] then return end
		local address = { thing = thing, field = field, source = source, item = item }
		--: is(address, packed.StatementAddress)
		local known_there = item == 0 and (field == of and of_on[place_of(address)] or field == gone and of_gone[place_of(address)]) or nil
		if known_there then
			-- Written twice, and taken back already: then that isn't so any more.
			local list = field == of and of_on or of_gone
			list[place_of(address)] = nil
			if field == gone then is_told[place_of(address)] = true end
		end
		local there = known_there or look(address)
		local value, when, wanted = there.value, there.when, there.wanted
		if when and kept:is_current_change(when) or not value and unsaid[packed.encode_address(address, 0)] then return end
		if not there.is_as_left then return note_left(thing, field, value == wanted and "already_reverted" or "changed") end
		if value == wanted and when == there.wanted_when then return end
		local before = kept:get_effective_value(thing, field, item, nil)
		kept:write_statement(thing, field, source, item, wanted, true)
		if not wanted then unsaid[packed.encode_address(address, 0)] = true end
		if before ~= (kept:get_effective_value(thing, field, item, nil)) then note_changed(thing) else note_left(thing, field, "same_value_by_others") end
	end)
	for thing, fate in pairs(fates) do
		if fate == "delete" and not kept:is_deleted(thing, nil) then
			local on = kept:get_parent(thing, nil)
			if not on or not made[on] then
				for _, other in ipairs(all_inside(scope, kept:get_object_id(thing))) do
					if not kept:is_deleted(kept:find_object_number(other) or 0, nil) then note_changed(kept:find_object_number(other) or 0) end
				end
				delete(scope, kept:get_object_id(thing))
			end
		end
	end
end

-- Taking back is a change like any other, so it reaches other places and can itself be looked up. Doing it again takes back that one.
local function step(scope, doing, direction, ended)
	--: is(scope, AccessScope)
	--: is(doing, String)
	--: is(direction, kept_things.UndoDirection)
	--: is(ended, Optional(UndoCallback))
	--: returns(Optional(UndoResult))
	local kept, changed, left = scope.kept, {}, {}
	--: is(changed, List(String))
	--: is(left, List(UnrevertedField))
	local back = { changed = changed, left = left, change = nil }
	--: is(back, UndoResult)
	local target = 0
	local is_done = perform(scope, "", function()
		local start = direction == "redo" and "again: " or "take back: "
		return "\0" .. packed.encode_leb128(#start) .. start .. "\3" .. packed.encode_leb128(target)
	end, function()
		-- Asked only here, as another process may have done something until now.
		target = kept:find_next_undo_step(doing, direction) or 0
		local n = direction == "redo" and kept:get_undoing_change(target) or target
		local change = kept:get_change(n)
		if not change then return end
		kept:set_undone_change(n)
		take_back(scope, n, change.encoded_addresses, back)
		-- With nothing to take back, the next step is about something else, or nobody could ever get past this.
		local has_written = kept:has_written()
		if has_written then back.change = kept:get_last_change_number() + 1 end
		kept:set_undo_state(target, not has_written and "settled" or direction == "redo" and "applied" or "undone")
	end, function(why)
		kept.changes:record_change("doing/" .. doing)
		kept.changes:record_change("doing/any")
		if ended then ended(why, not why and back or nil) end
	end)
	kept.changes:record_change("doing/" .. doing)
	kept.changes:record_change("doing/any")
	return is_done and back or nil
end

-- Writes what the author of this scope said then. A person also says what was heard then from others, if they say something else now:
-- so it looks as it did, and no program's words are changed.
local function put_back(scope, id, change, only)
	--: is(scope, AccessScope)
	--: is(id, String)
	--: is(change, Number)
	--: is(only, Optional(String))
	--: returns()
	local kept, source, is_person = scope.kept, source_of(scope), scope.author.program == ""
	local thing, field, of = kept:find_object_number(id), only and kept:find_name_number(only), kept:find_name_number("of")
	if thing and kept:was_ever_changed(thing) and not inside(scope, id) then error("this can't be changed here", 0) end
	if not thing or not source or only and not field then return end
	-- As it says all that it said, it can be restored.
	if is_person and not only and not kept:had_statements(thing, change) then
		if kept:had_statements(thing, nil) and not kept:is_deleted(thing, nil) then delete(scope, id) end
		return
	end
	local addresses = kept:list_statement_addresses(thing, field)
	local function say(one, value)
		--: is(one, packed.StatementAddress)
		--: is(value, Optional(String))
		--: returns()
		write(scope, id, kept:get_name(one.field), one.item ~= 0 and kept:get_object_id(one.item) or nil, value)
	end
	for _, one in ipairs(addresses) do
		-- What is in a smaller store stays in it.
		if one.source == source and not (scope.root and one.field == of) then
			local value = kept:get_statement_value(thing, one.field, source, one.item, change)
			if value ~= kept:get_statement_value(thing, one.field, source, one.item, nil) then say(one, value) end
		end
	end
	if not is_person then return end
	for _, one in ipairs(addresses) do
		if one.source ~= 0 and not (scope.root and one.field == of) then
			local value = kept:get_effective_value(thing, one.field, one.item, change)
			if value ~= (kept:get_effective_value(thing, one.field, one.item, nil)) then say(one, value or packed.ENCODED_NULL) end
		end
	end
end

-- What is handed out ------------------------------------------------------------------------------------------------------

local look_at, thing_of, store_of

function look_at(scope, id)
	--: is(scope, AccessScope)
	--: is(id, String)
	--: returns(ObjectSnapshot)
	local function looks(ids)
		--: is(ids, List(String))
		--: returns(List(ObjectSnapshot))
		local list = {}
		--: is(list, List(ObjectSnapshot))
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
		list_child_objects = function(with_deleted) return looks(parts(scope, id, with_deleted)) end,
		is_deleted = function() return flag(scope, id, "gone") == true end,
	}
end

local function scope_at(scope, change)
	--: is(scope, AccessScope)
	--: is(change, Number)
	--: returns(AccessScope)
	return { kept = scope.kept, shared = scope.shared, issued = scope.issued, author = scope.author, root = scope.root, at = change }
end

-- Undo reaches only what was done through this record, so its name counts only within what the record is for.
local function doing_of(scope, about, name)
	--: is(scope, AccessScope)
	--: is(about, String); is(name, String)
	--: returns(UndoHistory)
	if not packed.is_utf8(name) then error("not a name: it isn't UTF-8", 0) end
	local doing = table.concat({ scope.author.program, about, name }, "\0")
	local kept = scope.kept
	return {
		change = function(says, f, ended) return perform(scope, doing, function() return pack_words(scope, says) end, f, ended) end,
		says = function()
			kept.changes:record_read("doing/" .. doing)
			kept.changes:record_read("doing/*")
			local back, forth = kept:find_next_undo_step(doing, "undo"), kept:find_next_undo_step(doing, "redo")
			return back and words_of(scope, back), forth and words_of(scope, forth)
		end,
		undo_last_change = function(ended) return step(scope, doing, "undo", ended) end,
		redo_last_change = function(ended) return step(scope, doing, "redo", ended) end,
	}
end

-- All undos of one name that this author has, on whatever things: the last change of all of them is the next to be taken back.
local function doings_of(scope, name)
	--: is(scope, AccessScope)
	--: is(name, String)
	--: returns(CombinedUndoHistory)
	local kept, start, finish = scope.kept, scope.author.program .. "\0", "\0" .. name
	local function fits(doing)
		--: is(doing, String)
		--: returns(Boolean)
		local about = doing:sub(1, #start) == start and doing:sub(-#finish) == finish and doing:sub(#start + 1, -#finish - 1)
		return about and (about == "" or inside(scope, about)) or false
	end
	local function last(direction)
		--: is(direction, kept_things.UndoDirection)
		--: returns(Optional(String))
		kept.changes:record_read("doing/any")
		local doing, change = kept:find_last_undo_name(fits, direction)
		local _, newest = kept:find_last_undo_name(fits, "undo")
		-- After something new, nobody means what was taken back before that.
		if direction == "redo" and change and newest and newest > change then return nil end
		return doing
	end
	local function step_last(direction, ended)
		--: is(direction, kept_things.UndoDirection)
		--: is(ended, Optional(UndoCallback))
		--: returns(Optional(UndoResult))
		local doing = last(direction)
		return doing and step(scope, doing, direction, ended) or nil
	end
	return {
		says = function()
			local back, forth = last("undo"), last("redo")
			local n, other = back and kept:find_next_undo_step(back, "undo"), forth and kept:find_next_undo_step(forth, "redo")
			return n and words_of(scope, n), other and words_of(scope, other)
		end,
		undo_last_change = function(ended) return step_last("undo", ended) end,
		redo_last_change = function(ended) return step_last("redo", ended) end,
	}
end

function thing_of(scope, id)
	--: is(scope, AccessScope)
	--: is(id, String)
	--: returns(StoredObject)
	local function things(ids)
		--: is(ids, List(String))
		--: returns(List(StoredObject))
		local list = {}
		--: is(list, List(StoredObject))
		for i, other in ipairs(ids) do list[i] = thing_of(scope, other) end
		return list
	end
	local function word(field, after)
		--: is(field, String)
		--: is(after, Boolean)
		-- What can't be read now can't be read through words either.
		if field ~= "title" and scope.kept:find_object_number(id) and scope.kept:was_ever_changed(scope.kept:find_object_number(id) or 0) and not inside(scope, id) then
			error("only the title of this can be read here", 0)
		end
		local one = { thing = id, field = field, after = after }
		--: is(one, DescriptionPart)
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
		list_child_objects = function(with_deleted) return things(parts(scope, id, with_deleted)) end,
		is_deleted = function() return flag(scope, id, "gone") == true end,
		list_field_statements = function(field)
			read(scope, id, field)
			local kept, all = scope.kept, {}
			--: is(all, List(FieldStatement))
			local thing, name = kept:find_object_number(id), kept:find_name_number(field)
			if not thing or not name then return all end
			for _, one in ipairs(kept:get_statements(thing)) do
				local value, made = nil, nil
				if one.field == name then value, made = kept:get_statement_value(thing, name, one.source, 0, nil) end
				local change = made and kept:get_change(made)
				if value and change then
					all[#all + 1] = { value = packed.decode_plain_value(value), link = linked_id(scope, value), content = content_of(scope, value), author = { program = change.program_name, version = change.program_version } }
				end
			end
			table.sort(all, function(a, b)
				--: is(a, FieldStatement)
				--: is(b, FieldStatement)
				return a.author.program < b.author.program
			end)
			return all
		end,
		create_snapshot = function() return look_at(scope, id) end,
		set = function(field, value)
			if value == nil then write(scope, id, field, nil, packed.ENCODED_NULL) else write(scope, id, field, nil, packed.encode_value(value)) end
		end,
		set_link = function(field, thing)
			local to = thing and linkable(scope, thing)
			local kept = scope.kept
			if to and field == "of" and is_lost(kept, kept:ensure_object_number(to)) then error("what this would be on is deleted", 0) end
			write(scope, id, field, nil, to and packed.encode_link(scope.kept:ensure_object_number(to)) or packed.ENCODED_NULL)
		end,
		set_content = function(field, content)
			if not content then return write(scope, id, field, nil, packed.ENCODED_NULL) end
			local named, kept, contents = scope.issued.contents[content], scope.kept, scope.shared.contents
			if not named or not contents then error("this is no content of this store", 0) end
			-- What nothing names isn't kept forever. In a change nobody can take it away any more.
			if not kept:is_known_content(named.hash) and not contents:has_content(named.hash) then error("this content no longer exists, because it was never used", 0) end
			write(scope, id, field, nil, packed.encode_content_reference(named.hash, named.size))
		end,
		remove_own_statement = function(field) write(scope, id, field, nil, nil) end,
		add_object_link = function(field, thing, at) write(scope, id, field, linkable(scope, thing), packed.encode_value(at)) end,
		remove_link = function(field, thing) write(scope, id, field, linkable(scope, thing), packed.ENCODED_NULL) end,
		delete = function() delete(scope, id) end,
		restore = function() restore(scope, id) end,
		describe_value_before = function(field) return word(field, false) end,
		describe_value_after = function(field) return word(field, true) end,
		change = function(says, f, ended) return perform(scope, "", function() return pack_words(scope, says) end, f, ended) end,
		get_undo_history = function(name) return doing_of(scope, id, name) end,
		list_past_values = function(field, before, most) return was(scope, id, field, before or math.huge, most or MOST) end,
		at = function(change) return look_at(scope_at(scope, change), id) end,
		log = function(before, most)
			read(scope, id, "of")
			return log_of(scope, { id }, before or 2 ^ 53, most or MOST)
		end,
		restore_state = function(change, field) put_back(scope, id, change, field) end,
	}
	--: is(thing, StoredObject)
	scope.issued.things[thing] = { scope = scope, id = id }
	return thing
end

-- Finding -----------------------------------------------------------------------------------------------------------------

-- Whether something on another part can make it wrong, so all of them have to be known.
local function is_about_all(condition)
	--: is(condition, property.Condition)
	--: returns(Boolean)
	if condition.discriminator == "not" then return true end
	if condition.discriminator ~= "any of" then return false end
	for _, one in ipairs(condition.conditions) do if is_about_all(one) then return true end end
	return false
end

-- What a query asks for.
local function asked(scope, query)
	--: is(scope, AccessScope)
	--: is(query, Query)
	--: returns(found.ObjectQuery)
	local kept, root, kind, with_parts, links = scope.kept, scope.root, query.object_type, query.with_parts == true, {}
	--: is(links, List(found.LinkCondition))
	-- Copies, as whoever asked can change theirs later.
	for field, ids in pairs(query.links or {}) do
		local all = type(ids) == "string" and { ids } or ids
		--: is(all, List(String))
		for _, id in ipairs(all) do links[#links + 1] = { field = field, id = id } end
	end
	-- leading: those that things can be found by. of_all: those that need all parts
	local conditions, leading, of_all, has_more = {}, {}, {}, false
	--: is(conditions, List(property.Condition)); is(leading, List(found.IndexedCondition)); is(of_all, List(property.Condition))
	for _, one in ipairs(property.case_fold_conditions(query.conditions or {})) do
		if with_parts and is_about_all(one) then of_all[#of_all + 1], has_more = one, true else
			conditions[#conditions + 1] = one
			-- Creating cursors already queries the index of the whole store. For a smaller store, even the time that takes would reveal something.
			if not root and kept.property_index:create_condition_cursors(one)[1] then leading[#leading + 1] = { condition = one, condition_number = #conditions } else has_more = true end
		end
	end
	-- One of the links, or, after them, of the conditions: whether this thing by itself has it.
	-- Names that nothing uses yet can be used later, so they're looked up each time.
	local function meets(thing, i, at)
		--: is(thing, Number); is(i, Number)
		--: is(at, Optional(Number))
		--: returns(Boolean)
		local link = links[i]
		if not link then
			return property.matches_case_folded_conditions(kept:get_searchable_properties(thing, at), { conditions[i - #links] }) == true
		end
		local name, to = kept:find_name_number(link.field), kept:find_object_number(link.id)
		if not name or not to then return false end
		local single = kept:get_effective_value(thing, name, 0, at)
		if single and packed.decode_link(single) == to then return true end
		local item = kept:get_effective_value(thing, name, to, at)
		return item ~= nil and item ~= packed.ENCODED_NULL
	end
	local count = #links + #conditions
	local function never() return false end
	--: is(never, found.MatchStepFunction)
	local function always() return true end
	--: is(always, found.MatchStepFunction)
	local function trying(thing, at, parts_then, met)
		--: is(thing, Number); is(met, Optional(Number))
		--: is(at, Optional(Number))
		--: is(parts_then, Optional(Map(Number, List(Number))))
		--: returns(found.MatchStepFunction)
		if kept:is_deleted(thing, at) or root and not inside(scope, kept:get_object_id(thing)) then return never end
		if kind then
			local own = kept:get_object_type(thing, at)
			if own == 0 or own ~= kept:find_name_number(kind) then return never end
		end
		if count + #of_all == 0 then return kept:had_statements(thing, at) and always or never end
		local missing, of = {}, kept:find_name_number("of")
		--: is(missing, List(Number))
		for i = 1, count do if i ~= met and not meets(thing, i, at) then missing[#missing + 1] = i end end
		if #missing == 0 and #of_all == 0 then return always end
		if not with_parts then return never end
		local all, known, next_, last, together = { thing }, { [thing] = true }, 1, 0, {}
		--: is(together, List(property.Property))
		if #of_all > 0 then for i, one in ipairs(kept:get_searchable_properties(thing, at)) do together[i] = one end end
		if not of then return #missing == 0 and property.matches_case_folded_conditions(together, of_all) == true and always or never end
		--: is(all, List(Number))
		--: is(known, Map(Number, Boolean))
		local function look_at(part)
			--: is(part, Number)
			--: returns()
			if known[part] or kept:get_parent(part, at) ~= all[next_] or kept:is_deleted(part, at) then return end
			all[#all + 1], known[part] = part, true
			for i = #missing, 1, -1 do if meets(part, missing[i] or 0, at) then table.remove(missing, i) end end
			if #of_all > 0 then for _, one in ipairs(kept:get_searchable_properties(part, at)) do together[#together + 1] = one end end
		end
		return function(most)
			local whole = all[next_]
			if not whole then return false end
			local found_parts = kept:list_linking_objects(of, whole, last, most)
			for _, part in ipairs(found_parts) do look_at(part) end
			local reached = found_parts[most]
			if reached then
				last = reached
			else
				for _, part in ipairs(parts_then and parts_then[whole] or {}) do look_at(part) end
				next_, last = next_ + 1, 0
			end
			if #missing == 0 and #of_all == 0 then return true end
			if not all[next_] then return #missing == 0 and property.matches_case_folded_conditions(together, of_all) == true end
			return nil
		end
	end
	return { object_type_name = kind, sort_field = query.order, links = links, includes_parts = with_parts, indexed_conditions = leading, has_unindexed_conditions = has_more, root_object_id = root, create_match_step_function = trying, object_meets_requirement = meets,
		is_object_accessible = function(thing) return inside(scope, kept:get_object_id(thing)) end }
end

function store_of(scope)
	--: is(scope, AccessScope)
	--: returns(Store)
	local kept, root = scope.kept, scope.root
	local function is_here(id)
		--: is(id, String)
		--: returns(Boolean)
		local thing = kept:find_object_number(id)
		return thing ~= nil and kept:was_ever_changed(thing) and inside(scope, id)
	end
	return {
		find_object = function(id) return is_here(id) and thing_of(scope, id) or nil end,
		create_incoming_content = function()
			local contents, shared = scope.shared.contents, scope.shared
			if not contents then return nil, "this store was opened without its contents" end
			local incoming, why = contents:create_incoming_file()
			if not incoming then return nil, why end
			local is_over, trouble = false, nil
			--: is(trouble, Optional(String))
			return {
				write = function(bytes)
					if is_over then return nil, "this is over" end
					local ok, reason = incoming:append(bytes)
					trouble = trouble or reason
					return ok, reason
				end,
				finish = function(done)
					if is_over then error("this is over", 0) end
					is_over = true
					incoming:close()
					-- A part of it is another content.
					if trouble then
						contents:remove_incoming_file(incoming.name)
					end
					shared.take(incoming.name, nil, done, trouble)
				end,
				cancel = function()
					if is_over then return end
					is_over = true
					incoming:close()
					contents:remove_incoming_file(incoming.name)
				end,
			}
		end,
		create_object = function() return thing_of(scope, hash.hex_from_bytes(kept.random_bytes(16))) end,
		-- In a smaller store it's another name than outside, or a program could ask what there is.
		get_named_object = function(name) return thing_of(scope, hash.hex_from_bytes(hash.sha256((root and "in " .. root .. "\0" or "") .. name)):sub(1, 32)) end,
		change = function(says, f, ended) return perform(scope, "", function() return pack_words(scope, says) end, f, ended) end,
		get_undo_history = function(name) return doing_of(scope, root or "", name) end,
		get_combined_undo_history = function(name) return doings_of(scope, name) end,
		find_objects = function(query)
			return scope.shared.lists:find_objects(asked(scope, query))
		end,
		create_limited_store = function(thing)
			local id = linkable(scope, thing)
			if not inside(scope, id) then error("this isn't in here", 0) end
			return store_of({ kept = kept, shared = scope.shared, issued = scope.issued, author = scope.author, root = id, at = nil })
		end,
		log = function(before, most) return log_of_store(scope, before or 2 ^ 53, most or MOST) end,
		find_last_change_until = function(time) return kept:find_last_change_until(time) end,
		at = function(change)
			local past = scope_at(scope, change)
			return {
				find_object = function(id) return is_here(id) and look_at(past, id) or nil end,
				find_objects = function(query) return scope.shared.lists:find_past_objects(asked(scope, query), change) end,
			}
		end,
		restore_objects = function(change)
			local things, known = {}, {}
			--: is(things, List(Number))
			--: is(known, Map(Number, Boolean))
			kept:for_each_changed_object(change, 2 ^ 53, 2 ^ 31, function(thing)
				--: is(thing, Number)
				if not known[thing] then things[#things + 1], known[thing] = thing, true end
			end)
			for _, thing in ipairs(things) do
				local id = kept:get_object_id(thing)
				if inside(scope, id) then put_back(scope, id, change, nil) end
			end
		end,
	}
end

function M.open(options)
	--: is(options, StoreOptions)
	--: returns(Optional(StoreManager), Optional(String))
	local opened, why = kept_things.open_store_database({ library = options.library, memory = options.memory, path = options.path, random_bytes = options.random_bytes, now_unix_seconds = options.now_unix_seconds,
		now_ms = options.now_ms, is_helped = options.store_worker ~= nil })
	if not opened then return nil, why end
	local kept, things, words, named = opened, weak_map(), weak_map(), weak_map()
	--: is(named, Map(Content, ContentReference))
	--: is(things, Map(StoredObject, IssuedObject))
	--: is(words, Map(DescriptionPart, IssuedDescriptionPart))
	local issued = { things = things, words = words, contents = named }
	--: is(issued, IssuedRecords)
	local queue = {}
	--: is(queue, List(QueuedChange))
	local later, helper = options.schedule_processing or function() end, options.store_worker
	-- What has to be on the disk, for want of a helper.
	local settling = {}
	--: is(settling, List(Function({}, {})))
	local function is_helped()
		--: returns(Boolean)
		return helper ~= nil and helper.is_running()
	end
	local function tidy() if helper and helper.is_running() then helper.notify_pending_work() else later() end end
	local anywhere = nil
	--: is(anywhere, Optional(AccessScope))
	-- Contents that this process brings in, for want of a helper.
	-- told: when it was last said how far a change is.
	local contents, jobs, coming, told = options.content_files, {}, 0, 0
	--: is(jobs, List({ step = contents_of_stores.StoreContentStep, done = Function({ Optional(String), Optional(Number), Optional(String) }, {}) }))
	-- refused: it came to nothing already, which is said later as well.
	local function take(name, path, done, refused)
		--: is(name, String)
		--: is(path, Optional(String))
		--: is(done, Function({ Optional(Content), Optional(String) }, {}))
		--: is(refused, Optional(String))
		--: returns()
		local why_not = refused or not contents and "this store was opened without its contents" or nil
		if not contents or why_not then
			jobs[#jobs + 1] = { step = function() return true, nil, nil, why_not end, done = function(_, _, why) done(nil, why) end }
			return later()
		end
		coming = coming + 1
		local function finish(hashed, size, why)
			--: is(hashed, Optional(String)); is(size, Optional(Number)); is(why, Optional(String))
			--: returns()
			coming = coming - 1
			kept.changes:notify_readers("taking")
			done(hashed and anywhere and content_of(anywhere, packed.encode_content_reference(hashed, size or 0)) or nil, why)
		end
		local function here()
			jobs[#jobs + 1] = { step = contents:create_store_step_function(name, path), done = finish }
			later()
		end
		kept.changes:notify_readers("taking")
		if not helper or not helper.is_running() then return here() end
		helper.store_content(name, path, function(is_done, hashed, size, why) if is_done then finish(hashed, size, why) else here() end end)
	end
	local shared = { kept = kept, now_ms = options.now_ms, lists = found.create_object_lists(kept, options.memory, options.now_ms, later, tidy), queue = queue, later = later, tidy = tidy, log = options.log,
		contents = contents, take = take }
	--: is(shared, SharedState)
	anywhere = { kept = kept, shared = shared, issued = issued, author = PERSON, root = nil, at = nil }
	return {
		user_store = store_of({ kept = kept, shared = shared, issued = issued, author = PERSON, root = nil, at = nil }),
		create_program_store = function(author, thing)
			if author.program == "" or author.program:find("\0", 1, true) then error("a program needs a name", 0) end
			if not packed.is_utf8(author.program .. "\n" .. author.version) then error("not a name: it isn't UTF-8", 0) end
			local given = thing and things[thing]
			if thing and not given then error("this is no thing of this store", 0) end
			-- A copy, so that nobody can change afterwards who is speaking.
			return store_of({ kept = kept, shared = shared, issued = issued, author = { program = author.program, version = author.version }, root = given and given.id, at = nil })
		end,
		detect_external_changes = function() return kept:detect_external_changes() end,
		erase_objects = function(list, says, ended)
			--: is(list, List(StoredObject)); is(says, List(DescriptionPart)); is(ended, Optional(CompletionCallback))
			local scope = { kept = kept, shared = shared, issued = issued, author = PERSON, root = nil, at = nil }
			--: is(scope, AccessScope)
			local ids = {} --: is(ids, List(String))
			for i, one in ipairs(list) do
				local given = things[one]
				if not given then error("this is no thing of this store", 0) end
				ids[i] = given.id
			end
			return perform(scope, "", function() return pack_words(scope, says) end, function()
				for _, id in ipairs(ids) do
					for _, other in ipairs(all_inside(scope, id)) do
						local thing = kept:find_object_number(other)
						if thing then kept:erase_object(thing) end
					end
				end
			end, ended)
		end,
		import_file = function(path, done) take(contents and contents:create_incoming_name() or "", path, done) end,
		get_pending_import_count = function()
			kept.changes:record_read("taking")
			return coming
		end,
		get_content_path = function(content)
			local one = named[content]
			if not one or not contents then error("this is no content of this store", 0) end
			return contents:get_path(one.hash)
		end,
		process_pending_work = function(ms)
			local from = options.now_ms()
			-- What somebody did comes first, then what somebody looks at, then what nobody notices.
			local is_free = do_waiting(shared, true, ms)
			local is_going = kept.pausable_change ~= nil
			if is_going and from - told >= TOLD_MS then
				told = from
				kept.changes:notify_readers("waiting")
			end
			-- Lists that wait for being sorted.
			local has_orders = kept:retry_requested_orders()
			if not has_orders and helper then helper.notify_pending_work() end
			-- Each gets its share.
			local more, is_locked = shared.lists:process_pending_work(is_going and 0 or ms), false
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
				do
					more, is_locked = kept:finish_erasing(function(named, time)
						--: is(named, String); is(time, Number)
						if contents then contents:remove_erased_content(named, time) end
					end)
				end
				if not more then repeat more, is_locked = kept:process_pending_work() until not more or is_locked or options.now_ms() - from >= ms end
				if settling[1] and kept:sync_to_disk() then
					local done = settling
					settling = {}
					for _, one in ipairs(done) do one() end
				end
				if is_locked then more = false end
				is_locked = is_locked or settling[1] ~= nil
			end
			-- What is sorted now can be shown so.
			if more or is_going or jobs[1] or shared.lists:process_pending_work(0) then return 0 end
			return (is_locked or not is_free or not kept:retry_requested_orders()) and AGAIN_MS or nil
		end,
		get_pending_change_count = function()
			kept.changes:record_read("waiting")
			return #queue, kept:get_change_progress()
		end,
		sync = function(done)
			if not is_helped() and not kept.pausable_change and kept:sync_to_disk() then return true end
			local function wait()
				settling[#settling + 1] = done
				later()
			end
			if helper and helper.is_running() then helper.sync(function(is_settled) if is_settled then done() else wait() end end) else wait() end
			return false
		end,
		close = function()
			local from, left = options.now_ms(), #queue
			while not do_waiting(shared, false, CLOSING_MS) and options.now_ms() - from < CLOSING_MS do
				-- Not while something goes forward.
				if #queue < left or kept.pausable_change then from, left = options.now_ms(), #queue end
			end
			if queue[1] then options.log(#queue .. " changes are lost, as another process was writing all the time") end
			if coming > 0 then options.log(coming .. " contents weren't in yet and are lost") end
			if helper then helper.close() end
			kept:close()
			return #queue
		end,
	}
end

return M
