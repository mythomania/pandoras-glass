-- Copies in a store (object_store.store), which stay when the program ends. docs/clipboard.md, "A copy", lists the fields.
--
--   shelf_in_store({ keeper, now_ms, wake }) -> a Shelf
--
-- Each format is a part of its copy. Short texts are values, everything else is a content.
local found = require("object_store.query_results")
local json = require("web.json")
local property = require("search.property")
local shelves = require("clipboard.clipboard_history_store")
local stores = require("object_store.store")

--: local Copy = shelves.Copy
--: local Ended = shelves.Ended
--: extends(shelves.Ended, stores.CompletionCallback)
--: Options = { store_manager = stores.StoreManager, now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}) }
--: is_data_type(Options)

-- A hidden copy has another kind, so that nothing else has to be told to leave it out.
local KIND, HIDDEN = "copy", "deleted copy"
local SHELF, DROPPED, ONLY_COPIES = "on shelf", "dropped", "only copies"
-- Longer ones are contents (bytes).
local MOST_VALUE = 64 * 1024
-- What the types of the program's own formats begin with, and began with before its name changed, as in copies from then.
local OWN_TYPES, EARLIER_TYPES = "application/x-pdog-", "^application/x%-everything%-"
-- How often a result is looked at until it's complete (ms).

local AGAIN_MS = 8

local function new(o)
	--: is(o, Options)
	--: returns(shelves.Shelf)
	local keeper = o.store_manager
	local person = keeper.user_store
	local state, total = person.get_named_object("clipboard"), 0
	--: is(total, Number)

	local function change(says, make, told)
		--: is(says, String); is(make, Function({}, {})); is(told, Ended)
		--: returns()
		if person.change({ says }, make, told) then told(nil) end
	end
	-- enough: this many are sufficient; nil: all.
	local function wait_for(result, enough, told)
		--: is(result, found.QueryResult); is(enough, Optional(Number)); is(told, Function({}, {}))
		--: returns()
		local function look()
			if result.is_complete() or enough and result.count_items() >= enough then return told() end
			o.schedule(look, o.now_ms() + AGAIN_MS)
		end
		look()
	end

	local function format_of(part)
		--: is(part, stores.StoredObject)
		--: returns(Optional(shelves.Format))
		local type_, text, content = part.text("type"), part.text("data"), part.content("data")
		if not type_ then return nil end
		type_ = type_:gsub(EARLIER_TYPES, OWN_TYPES)
		if content then return { media_type = type_, size = content.size, read = content.read } end
		if not text then return nil end
		local bytes = text
		return { media_type = type_, size = #bytes, read = function(at, length) return bytes:sub(at + 1, at + length), nil end }
	end
	local function copy_of(thing)
		--: is(thing, stores.StoredObject)
		--: returns(Optional(Copy))
		local name, copied = thing.text("name"), thing.number("copied")
		if not name or not copied then return nil end
		local places, formats = {}, {} --: is(places, Map(shelves.Format, Number)); is(formats, List(shelves.Format))
		for _, part in ipairs(thing.list_child_objects()) do
			local one = format_of(part)
			if one then formats[#formats + 1], places[one] = one, part.number("place") or 0 end
		end
		table.sort(formats, function(a, b) return (places[a] or 0) < (places[b] or 0) end)
		return { id = thing.id, name = name, title = thing.text("title") or name, text = thing.text("text"), formats = formats, copied_at_unix_seconds = copied, program = thing.text("program"), is_guess = thing.flag("program is a guess") == true, origin = thing.text("origin") or "",
			left_out = thing.text("left out"), bytes = thing.number("bytes") or 0, is_on_shelf = thing.flag(SHELF) == true, is_dropped = thing.flag(DROPPED) == true, only_copies = thing.flag(ONLY_COPIES) == true }
	end
	local function things_of(copies)
		--: is(copies, List(Copy))
		--: returns(List(stores.StoredObject))
		local out = {} --: is(out, List(stores.StoredObject))
		for _, one in ipairs(copies) do out[#out + 1] = person.find_object(one.id) end
		return out
	end

	-- Contents have to be complete before the change that uses them.
	local function store_contents(formats, told)
		--: is(formats, List(shelves.NewFormat)); is(told, Function({ Optional(Map(String, stores.Content)), Optional(String) }, {}))
		--: returns()
		local out = {} --: is(out, Map(String, stores.Content))
		local function go_on(i)
			--: is(i, Number)
			--: returns()
			local one = formats[i]
			if not one then return told(out, nil) end
			if #one.bytes <= MOST_VALUE and json.is_utf8(one.bytes) then return go_on(i + 1) end
			local coming, why = person.create_incoming_content()
			if not coming then return told(nil, why) end
			local is_written, trouble = coming.write(one.bytes)
			if not is_written then
				coming.cancel()
				return told(nil, trouble)
			end
			coming.finish(function(content, reason)
				if not content then return told(nil, reason) end
				out[one.type] = content
				go_on(i + 1)
			end)
		end
		go_on(1)
	end

	local function by_name(name)
		--: is(name, String)
		--: returns(found.QueryResult)
		return person.find_objects({ conditions = { { discriminator = "text is", name = "name", text = name } } })
	end
	local function free_name(name, told)
		--: is(name, String); is(told, Function({ String }, {}))
		--: returns()
		local function try(number)
			--: is(number, Number)
			--: returns()
			local wanted = shelves.numbered(name, number)
			local others = by_name(wanted)
			wait_for(others, 1, function() if others.count_items() == 0 then told(wanted) else try(number + 1) end end)
		end
		try(1)
	end

	-- `total` is recalculated here, so it can't drift away from what is there.
	local function erase(things, says, told)
		--: is(things, List(stores.StoredObject)); is(says, String); is(told, Ended)
		--: returns()
		if #things == 0 then return told(nil) end
		local bytes = 0
		for _, one in ipairs(things) do bytes = bytes + (one.number("bytes") or 0) end
		local function ended(why)
			--: is(why, Optional(String))
			if not why then total = math.max(0, total - bytes) end
			told(why)
		end
		--: is(ended, stores.CompletionCallback)
		if keeper.erase_objects(things, { says }, ended) then ended(nil) end
	end
	-- All of both kinds, in the order of that field.
	local function everything(order, told)
		--: is(order, String); is(told, Function({ List(stores.StoredObject) }, {}))
		--: returns()
		local shown, hidden, out = person.find_objects({ object_type = KIND, order = order }), person.find_objects({ object_type = HIDDEN, order = order }), {}
		--: is(out, List(stores.StoredObject))
		wait_for(shown, nil, function() wait_for(hidden, nil, function()
			for _, result in ipairs({ shown, hidden }) do for _, id in ipairs(result.ids()) do out[#out + 1] = person.find_object(id) end end
			told(out)
		end) end)
	end

	local shelf = { bytes = function() return total end, keep = function(given, told)
		store_contents(given.formats, function(contents, why)
			if not contents then return told(nil, why) end
			local thing = person.get_named_object("copy\0" .. given.key)
			local function write(name)
				--: is(name, String)
				--: returns()
				local bytes_before, bytes = thing.number("bytes") or 0, 0
				change("Remember a copy", function()
					local parts = {} --: is(parts, Map(String, stores.StoredObject))
					for _, part in ipairs(thing.list_child_objects()) do parts[part.text("type") or ""] = part end
					local was_copied = thing.text("kind") == KIND and thing.flag(DROPPED) ~= true
					if not given.is_on_shelf then
						thing.set(DROPPED, nil)
					elseif thing.text("kind") ~= KIND then
						thing.set(DROPPED, true)
					end
					if given.is_on_shelf then
						thing.set(SHELF, true)
						thing.set(ONLY_COPIES, given.only_copies or nil)
					end
					thing.set("kind", KIND)
					thing.set("name", name)
					thing.set("title", given.title)
					if given.text then thing.set("text", given.text) end
					thing.set("copied", given.copied)
					-- Lists are sorted upwards, and the newest is to come first, also while the list isn't complete yet.
					thing.set("order", -given.copied)
					-- A copy that is put on the shelf expires as before once it isn't there anymore.
					if not (given.is_on_shelf and was_copied) then thing.set("expires", given.expires) end
					thing.set("origin", given.origin)
					thing.set("program", given.program)
					thing.set("program is a guess", given.is_guess or nil)
					thing.set("left out", given.left_out)
					for i, one in ipairs(given.formats) do
						local part, content = parts[one.type], contents[one.type]
						if not part then
							part = person.create_object()
							part.set("type", one.type)
							part.set_link("of", thing)
						end
						part.set("place", i)
						if content then part.set_content("data", content) else part.set("data", one.bytes) end
						part.set("bytes", #one.bytes)
						parts[one.type] = part
					end
					bytes = #(thing.text("text") or "")
					for _, part in pairs(parts) do bytes = bytes + (part.number("bytes") or 0) end
					thing.set("bytes", bytes)
				end, function(trouble)
					if trouble then return told(nil, trouble) end
					total = total + bytes - bytes_before
					told(copy_of(thing), nil)
				end)
			end
			local name = thing.text("name")
			if name then write(name) else free_name(given.name, write) end
		end)
	end, find = function(words, told)
		local result = person.find_objects({ object_type = KIND, order = "order", conditions = property.conditions_from_search_text(words) })
		wait_for(result, shelves.MOST, function()
			local out = {} --: is(out, List(Copy))
			for i = 1, math.min(shelves.MOST, result.count_items()) do
				local thing = person.find_object(result.find_key_at(i) or "")
				out[#out + 1] = thing and copy_of(thing)
			end
			told(out)
		end)
	end, one = function(name, told)
		local result = by_name(name)
		wait_for(result, 1, function()
			local thing = person.find_object(result.find_key_at(1) or "")
			told(thing and thing.text("kind") == KIND and copy_of(thing) or nil)
		end)
	end, hide = function(copies, is_hidden, told)
		change(is_hidden and "Delete copies" or "Restore copies", function() for _, thing in ipairs(things_of(copies)) do thing.set("kind", is_hidden and HIDDEN or KIND) end end, told)
	end, on_shelf = function(told)
		local result = person.find_objects({ object_type = KIND, order = "order", conditions = { { discriminator = "is so", name = SHELF, is_true = true } } })
		wait_for(result, nil, function()
			local out = {} --: is(out, List(Copy))
			for _, id in ipairs(result.ids()) do
				local thing = person.find_object(id)
				out[#out + 1] = thing and copy_of(thing)
			end
			told(out)
		end)
	end, put_on_shelf = function(copies, is_on, until_, told)
		change(is_on and "Put on the shelf" or "Remove from the shelf", function()
			for _, thing in ipairs(things_of(copies)) do
				thing.set(SHELF, is_on or nil)
				local is_dropped = thing.flag(DROPPED) == true
				thing.set("kind", (is_on or not is_dropped) and KIND or HIDDEN)
				if is_dropped then thing.set("expires", not is_on and until_ or nil) end
			end
		end, told)
	end, erase = function(copies, told) erase(things_of(copies), "Delete copies permanently", told) end, erase_all = function(told)
		everything("order", function(all)
			local out = {} --: is(out, List(stores.StoredObject))
			for _, one in ipairs(all) do if not one.flag(SHELF) then out[#out + 1] = one end end
			erase(out, "Clear the clipboard history", told)
		end)
	end, tidy = function(now, most_bytes, told)
		everything("order", function(all)
			local old, left, bytes = {}, {}, 0
			--: is(old, List(stores.StoredObject)); is(left, List(stores.StoredObject)); is(bytes, Number)
			for _, one in ipairs(all) do
				bytes = bytes + (one.number("bytes") or 0)
				if one.text("tag") or one.flag(SHELF) then continue end
				local expires = one.number("expires")
				if expires and expires <= now then old[#old + 1] = one else left[#left + 1] = one end
			end
			total = bytes
			for _, one in ipairs(old) do bytes = bytes - (one.number("bytes") or 0) end
			table.sort(left, function(a, b) return (a.number("copied") or 0) > (b.number("copied") or 0) end)
			while bytes > most_bytes and #left > 0 do
				local oldest = table.remove(left)
				if oldest then old[#old + 1], bytes = oldest, bytes - (oldest.number("bytes") or 0) end
			end
			erase(old, "Remove old copies", told)
		end)
	end, note = function(name, value) change("Clipboard history", function() state.set(name, value) end, function() end) end, noted = function(name) return state.number(name) end } --: is(shelf, shelves.Shelf)
	return shelf
end

return new
