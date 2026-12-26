-- Files in our own store (things.store, docs/store.md): each is a thing of one kind with a content, and its details are fields.
--
--   in_store({ tools, store, kind, content_field, tag_field, tag_kind, fields }) -> a collection.Collection
--     store: what the files are in. It's the store of one author, whom the changes are by. Its keeper has to be worked by somebody else (linux.stores)
--     tag_field: links to the tags of a file, which are things of their own, of the kind tag_kind, with the tag as their title
--     fields: what the other details are called, and what each is: a store can't say which fields a thing has, so what isn't here isn't a detail
--
-- A file can have any number of tags. Of the others it has one of each, and only of its type. A thing without a content isn't a file, and one that was deleted isn't found.
local collections = require("files.collection")
local files = require("files.file")
local named_texts = require("files.named_texts")
local property = require("finding.property")
local results = require("results")
local stores = require("things.store")

--: Kind = OneOf("text", "number", "yes or no", "time")
--: Options = { tools = results.Tools, store = stores.Store, kind = String, content_field = String, tag_field = String, tag_kind = String, fields = Map(String, Kind) }
--: local Running = results.Running
--: local Nothing = results.Nothing

-- How long until it's asked again whether a list is done, as docs/store.md says; how many files are told at once.
local AGAIN_MS, MOST = 20, 500
local TAG = property.names.tag

return function(options)
	--: is(options, Options)
	local tools, store, content_field, tag_field, fields = options.tools, options.store, options.content_field, options.tag_field, options.fields
	if fields[TAG] then error("the tags have a field of their own", 0) end
	local M, known = {}, weak_map()
	--: is(known, Map(files.File, String))
	local names = {} --: is(names, List(String))
	for name in pairs(fields) do names[#names + 1] = name end
	table.sort(names)

	local function value_of(thing, name)
		--: is(thing, stores.Thing)
		--: is(name, String)
		local kind = fields[name]
		if kind == "text" then
			local text = thing.text(name)
			return text and { is = "text", name = name, text = text }
		elseif kind == "yes or no" then
			local flag = thing.flag(name)
			if flag == nil then return nil end
			return { is = "yes or no", name = name, is_so = flag }
		elseif not kind then return nil end
		local number = thing.number(name)
		if not number then return nil end
		if kind == "time" then return { is = "time", name = name, unix_seconds = number } end
		return { is = "number", name = name, number = number }
	end
	--: is_function(value_of, { stores.Thing, String }, { Optional(property.Property) })
	local function details_of(thing)
		--: is(thing, stores.Thing)
		local details = {} --: is(details, List(property.Property))
		for _, tag in ipairs(thing.links(tag_field)) do
			local title = tag.text("title")
			if title and not tag.is_gone() then details[#details + 1] = property.tag(title) end
		end
		for _, name in ipairs(names) do
			local one = value_of(thing, name)
			if one then details[#details + 1] = one end
		end
		return details
	end
	--: is_function(details_of, { stores.Thing }, { List(property.Property) })
	-- What a field has to say for a detail that is no tag, or nil and why it can't.
	local function plain_of(detail)
		--: is(detail, property.Property)
		local kind = fields[detail.name]
		if not kind then return nil, "files there have no " .. detail.name end
		if detail.is ~= kind then return nil, detail.name .. " is a " .. kind .. " there, not a " .. detail.is end
		if detail.is == "text" then return detail.text
		elseif detail.is == "number" then return detail.number
		elseif detail.is == "time" then return detail.unix_seconds
		else return detail.is_so end
	end
	--: is_function(plain_of, { property.Property }, { Optional(stores.Plain), Optional(String) })
	-- Why files can't have it, or nil.
	local function problem_of(detail)
		--: is(detail, property.Property)
		if detail.name ~= TAG then
			local _, why = plain_of(detail)
			return why
		end
		if detail.is ~= "text" or detail.text == "" then return "a tag is a text" end
		return nil
	end
	--: is_function(problem_of, { property.Property }, { Optional(String) })
	-- Within a change.
	local function put(thing, detail)
		--: is(thing, stores.Thing)
		--: is(detail, property.Property)
		if detail.name == TAG then
			if detail.is ~= "text" then return end
			local tag = store.named(options.tag_kind .. " " .. detail.text)
			if tag.is_gone() then tag.restore() end
			if tag.text("title") ~= detail.text then
				tag.set("kind", options.tag_kind)
				tag.set("title", detail.text)
			end
			thing.add(tag_field, tag, "")
		else thing.set(detail.name, (plain_of(detail))) end
	end
	--: is_function(put, { stores.Thing, property.Property }, {})
	local function take_tags(thing, does_go)
		--: is(thing, stores.Thing)
		--: is(does_go, Function({ Optional(String) }, { Boolean }))
		for _, tag in ipairs(thing.links(tag_field)) do if does_go(tag.text("title")) then thing.take(tag_field, tag) end end
	end
	--: is_function(take_tags, { stores.Thing, Function({ Optional(String) }, { Boolean }) }, {})

	-- write: writes, or says why it can't. It runs when nobody else writes, perhaps again from its beginning. next_(): once it's stored
	local function change(words, write, fail, next_)
		--: is(words, String)
		--: is(write, Function({}, { Optional(String) }))
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({}, {}))
		local problem, is_over = nil, false
		--: is(problem, Optional(String))
		local function ended(why)
			--: is(why, Optional(String))
			if is_over then return end
			is_over = true
			tools.wake(function()
				local trouble = problem or why
				if trouble then fail(results.failed(trouble)) else next_() end
			end, tools.now_ms())
		end
		--: is(ended, stores.Ended)
		if store.change({ words }, function() problem = write() end, ended) then ended(nil) end
	end
	--: is_function(change, { String, Function({}, { Optional(String) }), Function({ results.Trouble }, {}), Function({}, {}) }, {})

	-- make(content): what is done with it once it's all there
	local function receiving(make)
		--: is(make, Function({ stores.Content, results.Told(files.File) }, {}))
		return function(told)
			local coming, why = store.receive()
			if not coming then return results.later(tools, told, results.failed(why or "the store can't take it")) end
			local writing = { write = function(piece, wrote)
				local ok, trouble = coming.write(piece)
				return results.later(tools, wrote, ok and results.nothing or results.failed(trouble or "the store can't take it"))
			end, finish = function(finished)
				coming.finish(function(content, trouble)
					if content then make(content, finished) else finished(results.failed(trouble or "the store can't take it")) end
				end)
				return { stop = function() end }
			end, give_up = function(gone)
				coming.drop()
				return results.later(tools, gone, results.nothing)
			end } --: is(writing, files.Writing)
			return results.later(tools, told, results.done(writing))
		end
	end
	--: is_function(receiving, { Function({ stores.Content, results.Told(files.File) }, {}) }, { Function({ results.Told(files.Writing) }, { Running }) })

	function M.file(id, content)
		--: is(id, String)
		--: is(content, stores.Content)
		local GONE, CHANGED = "it isn't there any more", "it was changed since"
		local function there()
			local thing = store.thing(id)
			if not thing or thing.is_gone() then return nil end
			return thing
		end
		--: is_function(there, {}, { Optional(stores.Thing) })
		local function changing(words, write, told)
			--: is(words, String)
			--: is(write, Function({ stores.Thing }, { Optional(String) }))
			--: is(told, results.Told(Nothing))
			change(words, function()
				local thing = there()
				if not thing then return GONE end
				return write(thing)
			end, told, function() told(results.nothing) end)
			return { stop = function() end }
		end
		--: is_function(changing, { String, Function({ stores.Thing }, { Optional(String) }), results.Told(Nothing) }, { Running })
		local function add(detail, is_only, told)
			--: is(detail, property.Property)
			--: is(is_only, Boolean)
			--: is(told, results.Told(Nothing))
			local why = problem_of(detail)
			if why then return results.later(tools, told, results.failed(why)) end
			return changing("set " .. detail.name, function(thing)
				local now = value_of(thing, detail.name)
				if now and not is_only and not named_texts.is_same(now, detail) then return "files there can have " .. detail.name .. " only once" end
				put(thing, detail)
				if detail.name == TAG and is_only then take_tags(thing, function(title) return detail.is == "text" and title ~= detail.text end) end
				return nil
			end, told)
		end
		--: is_function(add, { property.Property, Boolean, results.Told(Nothing) }, { Running })
		-- Only if it's still the content that this File is of.
		local begin = receiving(function(now, told)
			change("changed the content", function()
				local thing = there()
				if not thing then return GONE end
				local before = thing.content(content_field)
				if not before or before.hash ~= content.hash then return CHANGED end
				thing.set_content(content_field, now)
				return nil
			end, told, function() told(results.done(M.file(id, now))) end)
		end)
		local own = { is_same_as = function(other) return known[other] == id end, size_bytes = content.size, loses_if_changed = {},
			read_part = function(range, told)
				local thing = there()
				local now = thing and thing.content(content_field)
				if not now then return results.later(tools, told, results.failed(GONE)) end
				if now.hash ~= content.hash then return results.later(tools, told, results.failed(CHANGED)) end
				local bytes, why = content.read(range.from_byte, range.count_bytes)
				return results.later(tools, told, bytes and results.done(bytes) or results.failed(why or "it can't be read"))
			end, read = function(told)
				local thing = there()
				local now = thing and thing.content(content_field)
				if not now then return results.later(tools, told, results.failed(GONE)) end
				return files.read_whole(M.file(id, now), told)
			end, replace = function(bytes, told) return files.write_whole(begin, bytes, files.PIECE, told) end, replace_in_pieces = function(_, told) return begin(told) end,
			delete_everywhere = function(told)
				return changing("deleted it", function(thing)
					thing.delete()
					return nil
				end, told)
			end, list_details = function(told)
				local thing = there()
				return results.later(tools, told, thing and results.done(details_of(thing)) or results.failed(GONE))
			end, set_detail = function(detail, told) return add(detail, true, told) end, add_another_detail = function(detail, told) return add(detail, false, told) end,
			remove_detail = function(detail, told)
				return changing("removed " .. detail.name, function(thing)
					if detail.name == TAG then
						take_tags(thing, function(title) return detail.is == "text" and title == detail.text end)
						return nil
					end
					local now = value_of(thing, detail.name)
					if now and named_texts.is_same(now, detail) then thing.set(detail.name, nil) end
					return nil
				end, told)
			end } --: is(own, files.File)
		known[own] = id
		return own
	end
	--: is_function(M.file, { String, stores.Content }, { files.File })

	-- Tells those from the i-th on that are still files.
	local function tell(ids, i, wanted, told)
		--: is(ids, List(String))
		--: is(i, Number)
		--: is(wanted, property.Wanted)
		--: is(told, results.Told(results.Part(files.File)))
		local found, last = {}, math.min(i + MOST - 1, #ids)
		--: is(found, List(files.File))
		for at = i, last do
			local id = ids[at]
			local thing = id and store.thing(id)
			if id and thing and not thing.is_gone() then
				local content = thing.content(content_field)
				if content and property.fits(details_of(thing), wanted) then found[#found + 1] = M.file(id, content) end
			end
		end
		return results.later(tools, told, results.part(found, last < #ids and function(more) return tell(ids, last + 1, wanted, more) end or nil))
	end
	--: is_function(tell, { List(String), Number, property.Wanted, results.Told(results.Part(files.File)) }, { Running })

	local function adding(details)
		--: is(details, List(property.Property))
		local seen = {} --: is(seen, Set(String))
		for _, one in ipairs(details) do
			local why = problem_of(one)
			if why then return nil, why end
			if seen[one.name] and one.name ~= TAG then return nil, "files there can have " .. one.name .. " only once" end
			seen[one.name] = true
		end
		return receiving(function(content, told)
			local id = ""
			change("added a file", function()
				local thing = store.new()
				thing.set("kind", options.kind)
				thing.set_content(content_field, content)
				for _, one in ipairs(details) do put(thing, one) end
				id = thing.id
				return nil
			end, told, function() told(results.done(M.file(id, content))) end)
		end)
	end
	--: is_function(adding, { List(property.Property) }, { Optional(Function({ results.Told(files.Writing) }, { Running })), Optional(String) })

	local function find(wanted, told)
		local list, steps = store.find({ kind = options.kind }), results.steps()
		local function look()
			if steps.is_stopped() then return told({ is = "stopped" }) end
			if not list.is_done() then return tools.wake(look, tools.now_ms() + AGAIN_MS) end
			steps.now(tell(list.ids(), 1, wanted, told))
		end
		--: is_function(look, {}, {})
		tools.wake(look, tools.now_ms())
		return steps.running
	end
	--: is_function(find, { property.Wanted, results.Told(results.Part(files.File)) }, { Running })
	local own = { find = find, add_file = function(file, told)
		local begin, why = adding(file.details)
		if not begin then return results.later(tools, told, results.failed(why or "")) end
		return files.write_whole(begin, file.content, files.PIECE, told)
	end, add_file_in_pieces = function(details, told)
		local begin, why = adding(details)
		if not begin then return results.later(tools, told, results.failed(why or "")) end
		return begin(told)
	end, list_detail_names = function(told) return collections.list_names(function(listed) return find(property.anything, listed) end, told) end } --: is(own, collections.Collection)
	return own
end
