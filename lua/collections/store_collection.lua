-- Files in our own store (object_store.store, docs/store.md): each is a thing of one kind with a content, and its properties are fields.
--
--   in_store({ tools, store, kind, content_field, tag_field, tag_kind, fields }) -> a collection.Collection
--     store: what the files are in. It's the store of one author, whom the changes are by. Somebody else has to call its manager's process_pending_work (object_store.open_store)
--     tag_field: links to the tags of a file, which are things of their own, of the kind tag_kind, with the tag as their title
--     fields: what the other properties are called, and what each is: a store can't say which fields a thing has, so what isn't here isn't a property
--
-- A file can have any number of tags. Of the others it has one of each, and only of its type. A thing without a content isn't a file, and one that was deleted isn't found.
local collections = require("files.collection")
local files = require("files.file")
local named_texts = require("files.text_properties")
local property = require("search.property")
local results = require("results")
local record_encoding = require("object_store.record_encoding")
local stores = require("object_store.store")
local things_found = require("object_store.query_results")

--: Kind = OneOf("text", "number", "yes or no", "time")
--: Options = { tools = results.EventLoop, store = stores.Store, kind = String, content_field = String, tag_field = String, tag_kind = String, fields = Map(String, Kind) }
--: local Running = results.Operation
--: local Nothing = results.NoValue

-- How long until it's asked again whether a list is done, as docs/store.md says; how many files are told at once.
local AGAIN_MS, MOST = 20, 500
-- The store is asked once for each tag that fits; if there are more, all files are looked at.
local MOST_TAGS = 50
local TAG = property.names.tag

return function(options)
	--: is(options, Options)
	local tools, store, content_field, tag_field, fields = options.tools, options.store, options.content_field, options.tag_field, options.fields
	if fields[TAG] then error("tags are configured in a separate field", 0) end
	local M, known = {}, weak_map()
	--: is(known, Map(files.File, String))
	local names = {} --: is(names, List(String))
	for name in pairs(fields) do names[#names + 1] = name end
	table.sort(names)

	local function value_of(thing, name)
		--: is(thing, stores.StoredObject)
		--: is(name, String)
		--: returns(Optional(property.Property))
		local kind = fields[name]
		if kind == "text" then
			local text = thing.text(name)
			return text and { discriminator = "text", name = name, text = text }
		elseif kind == "yes or no" then
			local flag = thing.flag(name)
			if flag == nil then return nil end
			return { discriminator = "yes or no", name = name, is_true = flag }
		elseif not kind then return nil end
		local number = thing.number(name)
		if not number then return nil end
		if kind == "time" then return { discriminator = "time", name = name, unix_seconds = number } end
		return { discriminator = "number", name = name, number = number }
	end
	local function properties_of(thing)
		--: is(thing, stores.StoredObject)
		--: returns(List(property.Property))
		local properties = {} --: is(properties, List(property.Property))
		for _, tag in ipairs(thing.links(tag_field)) do
			local title = tag.text("title")
			if title and not tag.is_deleted() then properties[#properties + 1] = property.create_tag_property(title) end
		end
		for _, name in ipairs(names) do
			local one = value_of(thing, name)
			if one then properties[#properties + 1] = one end
		end
		return properties
	end
	-- What a field has to say for a property that is no tag, or nil and why it can't.
	local function plain_of(this_property)
		--: is(this_property, property.Property)
		--: returns(Optional(record_encoding.PlainPropertyValue), Optional(String))
		local kind = fields[this_property.name]
		if not kind then return nil, "files there can't have the property " .. this_property.name end
		if this_property.discriminator ~= kind then return nil, this_property.name .. " is a " .. kind .. " there, not a " .. this_property.discriminator end
		if this_property.discriminator == "text" then return this_property.text
		elseif this_property.discriminator == "number" then return this_property.number
		elseif this_property.discriminator == "time" then return this_property.unix_seconds
		else return this_property.is_true end
	end
	-- Why files can't have it, or nil.
	local function problem_of(this_property)
		--: is(this_property, property.Property)
		--: returns(Optional(String))
		if this_property.name ~= TAG then
			local _, why = plain_of(this_property)
			return why
		end
		if this_property.discriminator ~= "text" or this_property.text == "" then return "a tag has to be a non-empty text" end
		return nil
	end
	-- Within a change.
	local function put(thing, this_property)
		--: is(thing, stores.StoredObject)
		--: is(this_property, property.Property)
		--: returns()
		if this_property.name == TAG then
			if this_property.discriminator ~= "text" then return end
			local tag = store.get_named_object(options.tag_kind .. " " .. this_property.text)
			if tag.is_deleted() then tag.restore() end
			if tag.text("title") ~= this_property.text then
				tag.set("kind", options.tag_kind)
				tag.set("title", this_property.text)
			end
			thing.add_object_link(tag_field, tag, "")
		else thing.set(this_property.name, (plain_of(this_property))) end
	end
	local function take_tags(thing, does_go)
		--: is(thing, stores.StoredObject)
		--: is(does_go, Function({ Optional(String) }, { Boolean }))
		--: returns()
		for _, tag in ipairs(thing.links(tag_field)) do if does_go(tag.text("title")) then thing.remove_link(tag_field, tag) end end
	end

	-- write: writes, or says why it can't. It runs when nobody else writes, perhaps again from its beginning. next_(): once it's stored
	local function change(words, write, fail, next_)
		--: is(words, String)
		--: is(write, Function({}, { Optional(String) }))
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		local problem, is_over = nil, false
		--: is(problem, Optional(String))
		local function ended(why)
			--: is(why, Optional(String))
			if is_over then return end
			is_over = true
			tools.schedule(function()
				local trouble = problem or why
				if trouble then fail(results.failed(trouble)) else next_() end
			end, tools.now_ms())
		end
		--: is(ended, stores.CompletionCallback)
		if store.change({ words }, function() problem = write() end, ended) then ended(nil) end
	end

	-- make(content): what is done with it once it's all there
	local function receiving(make)
		--: is(make, Function({ stores.Content, results.ResultCallback(files.File) }, {}))
		--: returns(Function({ results.ResultCallback(files.FileContentWriter) }, { Running }))
		return function(told)
			local coming, why = store.create_incoming_content()
			if not coming then return results.deliver_later(tools, told, results.failed(why or "it can't be saved in the store")) end
			local writing = { write = function(piece, wrote)
				local ok, trouble = coming.write(piece)
				return results.deliver_later(tools, wrote, ok and results.success_without_value or results.failed(trouble or "it can't be saved in the store"))
			end, finish = function(finished)
				coming.finish(function(content, trouble)
					if content then make(content, finished) else finished(results.failed(trouble or "it can't be saved in the store")) end
				end)
				return { cancel = function() end }
			end, cancel = function(gone)
				coming.cancel()
				return results.deliver_later(tools, gone, results.success_without_value)
			end } --: is(writing, files.FileContentWriter)
			return results.deliver_later(tools, told, results.success(writing))
		end
	end

	function M.file(id, content)
		--: is(id, String)
		--: is(content, stores.Content)
		--: returns(files.File)
		local GONE, CHANGED = "it no longer exists", "it has changed since it was loaded"
		local function there()
			--: returns(Optional(stores.StoredObject))
			local thing = store.find_object(id)
			if not thing or thing.is_deleted() then return nil end
			return thing
		end
		local function changing(words, write, told)
			--: is(words, String)
			--: is(write, Function({ stores.StoredObject }, { Optional(String) }))
			--: is(told, results.ResultCallback(Nothing))
			--: returns(Running)
			change(words, function()
				local thing = there()
				if not thing then return GONE end
				return write(thing)
			end, told, function() told(results.success_without_value) end)
			return { cancel = function() end }
		end
		local function add(this_property, is_only, told)
			--: is(this_property, property.Property)
			--: is(is_only, Boolean)
			--: is(told, results.ResultCallback(Nothing))
			--: returns(Running)
			local why = problem_of(this_property)
			if why then return results.deliver_later(tools, told, results.failed(why)) end
			return changing("set " .. this_property.name, function(thing)
				local now = value_of(thing, this_property.name)
				if now and not is_only and not named_texts.is_same_property(now, this_property) then return "files there can only have one property called " .. this_property.name end
				put(thing, this_property)
				if this_property.name == TAG and is_only then take_tags(thing, function(title) return this_property.discriminator == "text" and title ~= this_property.text end) end
				return nil
			end, told)
		end
		-- Only if it's still the content that this File is of.
		local begin = receiving(function(now, told)
			change("changed the content", function()
				local thing = there()
				if not thing then return GONE end
				local before = thing.content(content_field)
				if not before or before.hash ~= content.hash then return CHANGED end
				thing.set_content(content_field, now)
				return nil
			end, told, function() told(results.success(M.file(id, now))) end)
		end)
		local own = { is_same_as = function(other) return known[other] == id end, size_bytes = content.size, data_losses_on_change = {},
			read_part = function(range, told)
				local thing = there()
				local now = thing and thing.content(content_field)
				if not now then return results.deliver_later(tools, told, results.failed(GONE)) end
				if now.hash ~= content.hash then return results.deliver_later(tools, told, results.failed(CHANGED)) end
				local bytes, why = content.read(range.from_byte, range.byte_count)
				return results.deliver_later(tools, told, bytes and results.success(bytes) or results.failed(why or "it can't be read"))
			end, read = function(told)
				local thing = there()
				local now = thing and thing.content(content_field)
				if not now then return results.deliver_later(tools, told, results.failed(GONE)) end
				return files.read_whole_file(M.file(id, now), told)
			end, replace = function(bytes, told) return files.write_in_chunks(begin, bytes, files.COPY_CHUNK_BYTES, told) end, replace_in_chunks = function(_, told) return begin(told) end,
			delete_everywhere = function(told)
				return changing("deleted it", function(thing)
					thing.delete()
					return nil
				end, told)
			end, list_properties = function(told)
				local thing = there()
				return results.deliver_later(tools, told, thing and results.success(properties_of(thing)) or results.failed(GONE))
			end, set_property = function(this_property, told) return add(this_property, true, told) end, add_another_property = function(this_property, told) return add(this_property, false, told) end,
			remove_property = function(this_property, told)
				return changing("removed " .. this_property.name, function(thing)
					if this_property.name == TAG then
						take_tags(thing, function(title) return this_property.discriminator == "text" and title == this_property.text end)
						return nil
					end
					local now = value_of(thing, this_property.name)
					if now and named_texts.is_same_property(now, this_property) then thing.set(this_property.name, nil) end
					return nil
				end, told)
			end } --: is(own, files.File)
		known[own] = id
		return own
	end

	-- Tells those from the i-th on that are still files.
	local function tell(ids, i, conditions, told)
		--: is(ids, List(String))
		--: is(i, Number)
		--: is(conditions, List(property.Condition))
		--: is(told, results.ResultCallback(results.ListPage(files.File)))
		--: returns(Running)
		local found, last = {}, math.min(i + MOST - 1, #ids)
		--: is(found, List(files.File))
		for at = i, last do
			local id = ids[at]
			local thing = id and store.find_object(id)
			if id and thing and not thing.is_deleted() then
				local content = thing.content(content_field)
				if content and property.matches_conditions(properties_of(thing), conditions) then found[#found + 1] = M.file(id, content) end
			end
		end
		return results.deliver_later(tools, told, results.success_with_list_page(found, last < #ids and function(more) return tell(ids, last + 1, conditions, more) end or nil))
	end

	local function adding(properties)
		--: is(properties, List(property.Property))
		--: returns(Optional(Function({ results.ResultCallback(files.FileContentWriter) }, { Running })), Optional(String))
		local seen = {} --: is(seen, Set(String))
		for _, one in ipairs(properties) do
			local why = problem_of(one)
			if why then return nil, why end
			if seen[one.name] and one.name ~= TAG then return nil, "files there can only have one property called " .. one.name end
			seen[one.name] = true
		end
		return receiving(function(content, told)
			local id = ""
			change("added a file", function()
				local thing = store.create_object()
				thing.set("kind", options.kind)
				thing.set_content(content_field, content)
				for _, one in ipairs(properties) do put(thing, one) end
				id = thing.id
				return nil
			end, told, function() told(results.success(M.file(id, content))) end)
		end)
	end

	-- The ids that several queries find, each once.
	local function ids_of(steps, queries, stopped, next_)
		--: is(steps, results.OperationSequence); is(queries, List(stores.Query)); is(stopped, Function({ results.ErrorResult }, {})); is(next_, Function({ List(String) }, {}))
		--: returns()
		local lists = {}
		--: is(lists, List(things_found.QueryResult))
		for i, query in ipairs(queries) do lists[i] = store.find_objects(query) end
		local function look()
			--: returns()
			if steps.is_canceled() then return stopped({ discriminator = "stopped" }) end
			for _, list in ipairs(lists) do if not list.is_complete() then return tools.schedule(look, tools.now_ms() + AGAIN_MS) end end
			local all, seen, first = {}, {}, lists[1]
			--: is(all, List(String)); is(seen, Set(String))
			if first and #lists == 1 then return next_(first.ids()) end
			for _, list in ipairs(lists) do
				for _, id in ipairs(list.ids()) do if not seen[id] then all[#all + 1], seen[id] = id, true end end
			end
			next_(all)
		end
		tools.schedule(look, tools.now_ms())
	end

	local function find(conditions, told)
		--: is(conditions, List(property.Condition)); is(told, results.ResultCallback(results.ListPage(files.File)))
		--: returns(Running)
		local steps, asked, of_tag = results.create_operation_sequence(), {}, nil
		--: is(asked, List(property.Condition)); is(of_tag, Optional(OneOf(property.TextContains, property.TextEquals)))
		-- The store is asked for no fewer than fit, and what it tells is looked at. It has the tags as things of their own, and takes a number for a time as well, so "not" would leave some out.
		for _, one in ipairs(conditions) do
			if one.discriminator == "not" or one.discriminator == "any of" then continue
			elseif one.discriminator == "text has" or one.discriminator == "text is" then
				if one.name and one.name ~= TAG then asked[#asked + 1] = one elseif not of_tag or one.name and not of_tag.name then of_tag = one end
			else if one.name and one.name ~= TAG then asked[#asked + 1] = one end end
		end
		local function query_with(more, tag)
			--: is(more, Optional(property.Condition)); is(tag, Optional(String))
			--: returns(stores.Query)
			local all, links = {}, {}
			--: is(all, List(property.Condition)); is(links, Map(String, OneOf(String, List(String))))
			for i, one in ipairs(asked) do all[i] = one end
			all[#all + 1] = more
			if tag then links[tag_field] = tag end
			return { object_type = options.kind, conditions = all, links = links }
		end
		local function go_on(queries)
			--: is(queries, List(stores.Query))
			--: returns()
			ids_of(steps, queries, told, function(ids) steps.set_current_operation(tell(ids, 1, conditions, told)) end)
		end
		local wanted = of_tag
		if not wanted then
			go_on({ query_with(nil, nil) })
			return steps.operation
		end
		local title = property.names.title
		local called = { discriminator = "text has", name = title, text = wanted.text } --: is(called, property.Condition)
		if wanted.discriminator == "text is" then called = { discriminator = "text is", name = title, text = wanted.text } else end
		ids_of(steps, { { object_type = options.tag_kind, conditions = { called } } }, told, function(tags)
			if #tags > MOST_TAGS then return go_on({ query_with(nil, nil) }) end
			local queries = {}
			--: is(queries, List(stores.Query))
			if not wanted.name then queries[1] = query_with(wanted, nil) end
			for _, tag in ipairs(tags) do queries[#queries + 1] = query_with(nil, tag) end
			go_on(queries)
		end)
		return steps.operation
	end
	local own = { find_items = find, add_file = function(file, told)
		local begin, why = adding(file.properties)
		if not begin then return results.deliver_later(tools, told, results.failed(why or "")) end
		return files.write_in_chunks(begin, file.content, files.COPY_CHUNK_BYTES, told)
	end, add_file_in_chunks = function(properties, told)
		local begin, why = adding(properties)
		if not begin then return results.deliver_later(tools, told, results.failed(why or "")) end
		return begin(told)
	end, list_property_names = function(told) return collections.list_property_names_of_files(function(listed) return find({}, listed) end, told) end } --: is(own, collections.Collection)
	return own
end
