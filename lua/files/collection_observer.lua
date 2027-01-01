-- From lua/files/collection.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local collection = require("files.collection")
local results = require("results")
local call_observer = require("call_observer")
local property = require("search.property")
local property_observer = require("search.property_observer")
local file = require("files.file")
local file_observer = require("files.file_observer")

--: Place = OneOf("File.read", "File.read_part", "File.replace", "FileContentWriter.write", "NewCollectionFile.content", "TextContains.text", "TextEquals.text", "TextProperty.text", "UnreadText.read")
--: NewCollectionFile = { content = call_observer.ObservedContent, properties = List(property_observer.Property) }
--: Collection_find_items = { does = "collection.Collection.find_items", on = collection.Collection, given = List(property_observer.Condition), part = Number, result = Optional(results.Result(call_observer.ObservedListPage(file.File))) }
--: Collection_add_file = { does = "collection.Collection.add_file", on = collection.Collection, given = NewCollectionFile, result = Optional(results.Result(file.File)) }
--: Collection_add_file_in_chunks = { does = "collection.Collection.add_file_in_chunks", on = collection.Collection, given = List(property_observer.Property), result = Optional(results.Result(file.FileContentWriter)) }
--: Collection_list_property_names = { does = "collection.Collection.list_property_names", on = collection.Collection, result = Optional(results.Result(List(String))) }
--: Call = OneOf(Collection_find_items, Collection_add_file, Collection_add_file_in_chunks, Collection_list_property_names, property_observer.Call, file_observer.FileContentWriter_write, file_observer.FileContentWriter_finish, file_observer.FileContentWriter_cancel, file_observer.File_read, file_observer.File_read_part, file_observer.File_replace, file_observer.File_replace_in_chunks, file_observer.File_set_is_program, file_observer.File_set_changed_at, file_observer.File_delete_everywhere, file_observer.File_list_properties, file_observer.File_set_property, file_observer.File_add_another_property, file_observer.File_remove_property)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Collection = Optional(Function({ collection.Collection }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})), FileContentWriter = Optional(Function({ file.FileContentWriter }, {})), File = Optional(Function({ file.File }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Collection_originals = weak_map() --: is(Collection_originals, Map(collection.Collection, collection.Collection))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function property_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(property_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function property_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(property_observer.Visitor)
	return { UnreadText = visitor.UnreadText }
end
local function kind_property_Property(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(property.Property, property_observer.Property))
	return property_observer.kinds.Property(property_watcher(watcher))
end
local function kind_property_Condition(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(property.Condition, property_observer.Condition))
	return property_observer.kinds.Condition(property_watcher(watcher))
end

local function file_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(file_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function file_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(file_observer.Visitor)
	return { UnreadText = visitor.UnreadText, FileContentWriter = visitor.FileContentWriter, File = visitor.File }
end
local function walk_file_FileContentWriter(value, visitor)
	--: is(value, file.FileContentWriter)
	--: is(visitor, Visitor)
	--: returns()
	file_observer.walks.FileContentWriter(value, file_visitor(visitor))
end
local function kind_file_FileContentWriter(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(file.FileContentWriter, file.FileContentWriter))
	return file_observer.kinds.FileContentWriter(file_watcher(watcher))
end
local function walk_file_File(value, visitor)
	--: is(value, file.File)
	--: is(visitor, Visitor)
	--: returns()
	file_observer.walks.File(value, file_visitor(visitor))
end
local function kind_file_File(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(file.File, file.File))
	return file_observer.kinds.File(file_watcher(watcher))
end

function kinds.NewCollectionFile(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(collection.NewCollectionFile, NewCollectionFile))
	local function create_observed_value(value)
		--: is(value, collection.NewCollectionFile)
		--: returns(NewCollectionFile)
		local own = { content = call_observer.create_content_wrapper(keeps(watcher, "NewCollectionFile.content")).create_observed_value(value.content), properties = call_observer.create_list_wrapper(kind_property_Property(watcher)).create_observed_value(value.properties) } --: is(own, NewCollectionFile)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.NewCollectionFile(value)
	--: is(value, NewCollectionFile)
	--: returns(String)
	return call_observer.format_record("NewCollectionFile", call_observer.format_field("content", call_observer.text_from_content(value.content)) .. call_observer.format_field("properties", call_observer.create_list_formatter(property_observer.texts.Property)(value.properties)))
end

function kinds.Collection(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(collection.Collection, collection.Collection))
	local function unwrap(value)
		--: is(value, collection.Collection)
		--: returns(collection.Collection)
		return Collection_originals[value] or value
	end
	local function wrap(value)
		--: is(value, collection.Collection)
		--: returns(collection.Collection)
		local own_find_items = value.find_items
		local own_add_file = value.add_file
		local own_add_file_in_chunks = value.add_file_in_chunks
		local own_list_property_names = value.list_property_names
		local kept = {} --: is(kept, List(collection.Collection))
		local function on() return kept[1] or value end
		local wrapped = {
			find_items = function(given, told)
			local given_noted = call_observer.create_list_wrapper(kind_property_Condition(watcher)).create_observed_value(given)
			return call_observer.wrap_list_function(function(own_told) return own_find_items(call_observer.create_list_wrapper(kind_property_Condition(watcher)).unwrap(given), own_told) end, kind_file_File(watcher), watcher.began, function(part, result)
				local call = { does = "collection.Collection.find_items", on = on(), given = given_noted, part = part, result = result } --: is(call, Collection_find_items)
				return call
			end, 1)(told)
		end,
			add_file = own_add_file and function(given, told)
			local given_noted = kinds.NewCollectionFile(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_file(kinds.NewCollectionFile(watcher).unwrap(given), own_told) end, kind_file_File(watcher), watcher.began, function(result)
				local call = { does = "collection.Collection.add_file", on = on(), given = given_noted, result = result } --: is(call, Collection_add_file)
				return call
			end)(told)
		end or nil,
			add_file_in_chunks = own_add_file_in_chunks and function(given, told)
			local given_noted = call_observer.create_list_wrapper(kind_property_Property(watcher)).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_file_in_chunks(call_observer.create_list_wrapper(kind_property_Property(watcher)).unwrap(given), own_told) end, kind_file_FileContentWriter(watcher), watcher.began, function(result)
				local call = { does = "collection.Collection.add_file_in_chunks", on = on(), given = given_noted, result = result } --: is(call, Collection_add_file_in_chunks)
				return call
			end)(told)
		end or nil,
			list_property_names = own_list_property_names and call_observer.wrap_async_function(own_list_property_names, call_observer.create_list_wrapper(call_observer.text_wrapper), watcher.began, function(result)
				local call = { does = "collection.Collection.list_property_names", on = on(), result = result } --: is(call, Collection_list_property_names)
				return call
			end) or nil,
		} --: is(wrapped, collection.Collection)
		kept[1] = wrapped
		Collection_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Collection(_)
	--: is(_, collection.Collection)
	--: returns(String)
	return "Collection"
end
function walks.Collection(value, visitor)
	--: is(value, collection.Collection)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Collection
	if take then take(value) end
end

function M.Collection(value, watcher)
	--: is(value, collection.Collection)
	--: is(watcher, Watcher)
	--: returns(collection.Collection)
	return kinds.Collection(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "property.UnreadText.read" then
		property_observer.visit(call, property_visitor(visitor))
	elseif call.does == "file.FileContentWriter.write" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.FileContentWriter.finish" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.FileContentWriter.cancel" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.read" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.read_part" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.replace" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.replace_in_chunks" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_is_program" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_changed_at" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.delete_everywhere" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.list_properties" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_property" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.add_another_property" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.remove_property" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "collection.Collection.find_items" then
		walks.Collection(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list_page(walk_file_File))(call.result, visitor)
	elseif call.does == "collection.Collection.add_file" then
		walks.Collection(call.on, visitor)
		call_observer.walk_result(walk_file_File)(call.result, visitor)
	elseif call.does == "collection.Collection.add_file_in_chunks" then
		walks.Collection(call.on, visitor)
		call_observer.walk_result(walk_file_FileContentWriter)(call.result, visitor)
	else
		walks.Collection(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "property.UnreadText.read" then
		return property_observer.to_text(call)
	elseif call.does == "file.FileContentWriter.write" then
		return file_observer.to_text(call)
	elseif call.does == "file.FileContentWriter.finish" then
		return file_observer.to_text(call)
	elseif call.does == "file.FileContentWriter.cancel" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.read" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.read_part" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.replace" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.replace_in_chunks" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.set_is_program" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.set_changed_at" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.delete_everywhere" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.list_properties" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.set_property" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.add_another_property" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.remove_property" then
		return file_observer.to_text(call)
	elseif call.does == "collection.Collection.find_items" then
		return texts.Collection(call.on) .. ": find_items(" .. call_observer.create_list_formatter(property_observer.texts.Condition)(call.given) .. ", part " .. call.part .. ")" .. call_observer.create_result_formatter(call_observer.create_list_page_formatter(file_observer.texts.File))(call.result)
	elseif call.does == "collection.Collection.add_file" then
		return texts.Collection(call.on) .. ": add_file(" .. texts.NewCollectionFile(call.given) .. ")" .. call_observer.create_result_formatter(file_observer.texts.File)(call.result)
	elseif call.does == "collection.Collection.add_file_in_chunks" then
		return texts.Collection(call.on) .. ": add_file_in_chunks(" .. call_observer.create_list_formatter(property_observer.texts.Property)(call.given) .. ")" .. call_observer.create_result_formatter(file_observer.texts.FileContentWriter)(call.result)
	else
		return texts.Collection(call.on) .. ": list_property_names()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(call_observer.quote_text))(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
