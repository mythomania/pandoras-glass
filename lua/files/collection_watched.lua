-- From lua/files/collection.lua. Made by tools/watched/write.lua: don't change it here.
local collection = require("files.collection")
local results = require("results")
local watching = require("watching")
local property = require("finding.property")
local property_watched = require("finding.property_watched")
local file = require("files.file")
local file_watched = require("files.file_watched")

--: Place = OneOf("File.read", "File.read_part", "File.replace", "NewFile.content", "Text.text", "TextHas.text", "TextIs.text", "UnreadText.read", "Writing.write")
--: NewFile = { content = watching.Content, properties = List(property_watched.Property) }
--: Collection_find = { does = "collection.Collection.find", on = collection.Collection, given = List(property_watched.Condition), part = Number, result = Optional(results.Result(watching.SomeOf(file.File))) }
--: Collection_add_file = { does = "collection.Collection.add_file", on = collection.Collection, given = NewFile, result = Optional(results.Result(file.File)) }
--: Collection_add_file_in_pieces = { does = "collection.Collection.add_file_in_pieces", on = collection.Collection, given = List(property_watched.Property), result = Optional(results.Result(file.Writing)) }
--: Collection_list_property_names = { does = "collection.Collection.list_property_names", on = collection.Collection, result = Optional(results.Result(List(String))) }
--: Call = OneOf(Collection_find, Collection_add_file, Collection_add_file_in_pieces, Collection_list_property_names, property_watched.Call, file_watched.Writing_write, file_watched.Writing_finish, file_watched.Writing_give_up, file_watched.File_read, file_watched.File_read_part, file_watched.File_replace, file_watched.File_replace_in_pieces, file_watched.File_set_is_program, file_watched.File_delete_everywhere, file_watched.File_list_properties, file_watched.File_set_property, file_watched.File_add_another_property, file_watched.File_remove_property)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Collection = Optional(Function({ collection.Collection }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})), Writing = Optional(Function({ file.Writing }, {})), File = Optional(Function({ file.File }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Collection_originals = weak_map() --: is(Collection_originals, Map(collection.Collection, collection.Collection))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function property_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
--: is_function(property_watcher, { Watcher }, { property_watched.Watcher })
local function property_visitor(visitor)
	--: is(visitor, Visitor)
	return { UnreadText = visitor.UnreadText }
end
--: is_function(property_visitor, { Visitor }, { property_watched.Visitor })
local function walk_property_Property(value, visitor)
	--: is(value, property_watched.Property)
	--: is(visitor, Visitor)
	property_watched.walks.Property(value, property_visitor(visitor))
end
local function kind_property_Property(watcher)
	--: is(watcher, Watcher)
	return property_watched.kinds.Property(property_watcher(watcher))
end
local function kind_property_Condition(watcher)
	--: is(watcher, Watcher)
	return property_watched.kinds.Condition(property_watcher(watcher))
end

local function file_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
--: is_function(file_watcher, { Watcher }, { file_watched.Watcher })
local function file_visitor(visitor)
	--: is(visitor, Visitor)
	return { UnreadText = visitor.UnreadText, Writing = visitor.Writing, File = visitor.File }
end
--: is_function(file_visitor, { Visitor }, { file_watched.Visitor })
local function walk_file_Writing(value, visitor)
	--: is(value, file.Writing)
	--: is(visitor, Visitor)
	file_watched.walks.Writing(value, file_visitor(visitor))
end
local function kind_file_Writing(watcher)
	--: is(watcher, Watcher)
	return file_watched.kinds.Writing(file_watcher(watcher))
end
local function walk_file_File(value, visitor)
	--: is(value, file.File)
	--: is(visitor, Visitor)
	file_watched.walks.File(value, file_visitor(visitor))
end
local function kind_file_File(watcher)
	--: is(watcher, Watcher)
	return file_watched.kinds.File(file_watcher(watcher))
end

function kinds.NewFile(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, collection.NewFile)
		local own = { content = watching.content(keeps(watcher, "NewFile.content")).note(value.content), properties = watching.list(kind_property_Property(watcher)).note(value.properties) } --: is(own, NewFile)
		return own
	end
	--: is_function(note, { collection.NewFile }, { NewFile })
	local function unwrap(value)
		--: is(value, collection.NewFile)
		return { content = value.content, properties = watching.list(kind_property_Property(watcher)).unwrap(value.properties) }
	end
	--: is_function(unwrap, { collection.NewFile }, { collection.NewFile })
	local function wrap(value)
		--: is(value, collection.NewFile)
		return {
			content = value.content,
			properties = watching.list(kind_property_Property(watcher)).wrap(value.properties),
		}
	end
	--: is_function(wrap, { collection.NewFile }, { collection.NewFile })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.NewFile, { Watcher }, { watching.Kind(collection.NewFile, NewFile) })
function texts.NewFile(value)
	--: is(value, NewFile)
	return watching.fields("NewFile", watching.field("content", watching.content_text(value.content)) .. watching.field("properties", watching.list_text(property_watched.texts.Property)(value.properties)))
end
function walks.NewFile(value, visitor)
	--: is(value, NewFile)
	--: is(visitor, Visitor)
	watching.walk_list(walk_property_Property)(value.properties, visitor)
end

function kinds.Collection(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, collection.Collection)
		return Collection_originals[value] or value
	end
	--: is_function(unwrap, { collection.Collection }, { collection.Collection })
	local function wrap(value)
		--: is(value, collection.Collection)
		local own_find = value.find
		local own_add_file = value.add_file
		local own_add_file_in_pieces = value.add_file_in_pieces
		local own_list_property_names = value.list_property_names
		local kept = {} --: is(kept, List(collection.Collection))
		local function on() return kept[1] or value end
		local wrapped = {
			find = function(given, told)
			local given_noted = watching.list(kind_property_Condition(watcher)).note(given)
			return watching.listed(function(own_told) return own_find(watching.list(kind_property_Condition(watcher)).unwrap(given), own_told) end, kind_file_File(watcher), watcher.began, function(part, result)
				local call = { does = "collection.Collection.find", on = on(), given = given_noted, part = part, result = result } --: is(call, Collection_find)
				return call
			end, 1)(told)
		end,
			add_file = own_add_file and function(given, told)
			local given_noted = kinds.NewFile(watcher).note(given)
			return watching.called(function(own_told) return own_add_file(kinds.NewFile(watcher).unwrap(given), own_told) end, kind_file_File(watcher), watcher.began, function(result)
				local call = { does = "collection.Collection.add_file", on = on(), given = given_noted, result = result } --: is(call, Collection_add_file)
				return call
			end)(told)
		end or nil,
			add_file_in_pieces = own_add_file_in_pieces and function(given, told)
			local given_noted = watching.list(kind_property_Property(watcher)).note(given)
			return watching.called(function(own_told) return own_add_file_in_pieces(watching.list(kind_property_Property(watcher)).unwrap(given), own_told) end, kind_file_Writing(watcher), watcher.began, function(result)
				local call = { does = "collection.Collection.add_file_in_pieces", on = on(), given = given_noted, result = result } --: is(call, Collection_add_file_in_pieces)
				return call
			end)(told)
		end or nil,
			list_property_names = own_list_property_names and watching.called(own_list_property_names, watching.list(watching.text), watcher.began, function(result)
				local call = { does = "collection.Collection.list_property_names", on = on(), result = result } --: is(call, Collection_list_property_names)
				return call
			end) or nil,
		} --: is(wrapped, collection.Collection)
		kept[1] = wrapped
		Collection_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { collection.Collection }, { collection.Collection })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Collection, { Watcher }, { watching.Kind(collection.Collection, collection.Collection) })
function texts.Collection(_)
	--: is(_, collection.Collection)
	return "Collection"
end
function walks.Collection(value, visitor)
	--: is(value, collection.Collection)
	--: is(visitor, Visitor)
	local take = visitor.Collection
	if take then take(value) end
end

function M.Collection(value, watcher)
	--: is(value, collection.Collection)
	--: is(watcher, Watcher)
	return kinds.Collection(watcher).wrap(value)
end
--: is_function(M.Collection, { collection.Collection, Watcher }, { collection.Collection })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "property.UnreadText.read" then
		property_watched.visit(call, property_visitor(visitor))
	elseif call.does == "file.Writing.write" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.Writing.finish" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.Writing.give_up" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.read" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.read_part" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.replace" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.replace_in_pieces" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_is_program" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.delete_everywhere" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.list_properties" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_property" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.add_another_property" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.remove_property" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "collection.Collection.find" then
		walks.Collection(call.on, visitor)
		watching.walk_result(watching.walk_some(walk_file_File))(call.result, visitor)
	elseif call.does == "collection.Collection.add_file" then
		walks.Collection(call.on, visitor)
		walks.NewFile(call.given, visitor)
		watching.walk_result(walk_file_File)(call.result, visitor)
	elseif call.does == "collection.Collection.add_file_in_pieces" then
		walks.Collection(call.on, visitor)
		watching.walk_list(walk_property_Property)(call.given, visitor)
		watching.walk_result(walk_file_Writing)(call.result, visitor)
	else
		walks.Collection(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "property.UnreadText.read" then
		return property_watched.to_text(call)
	elseif call.does == "file.Writing.write" then
		return file_watched.to_text(call)
	elseif call.does == "file.Writing.finish" then
		return file_watched.to_text(call)
	elseif call.does == "file.Writing.give_up" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.read" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.read_part" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.replace" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.replace_in_pieces" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.set_is_program" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.delete_everywhere" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.list_properties" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.set_property" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.add_another_property" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.remove_property" then
		return file_watched.to_text(call)
	elseif call.does == "collection.Collection.find" then
		return texts.Collection(call.on) .. ": find(" .. watching.list_text(property_watched.texts.Condition)(call.given) .. ", part " .. call.part .. ")" .. watching.result_text(watching.some_text(file_watched.texts.File))(call.result)
	elseif call.does == "collection.Collection.add_file" then
		return texts.Collection(call.on) .. ": add_file(" .. texts.NewFile(call.given) .. ")" .. watching.result_text(file_watched.texts.File)(call.result)
	elseif call.does == "collection.Collection.add_file_in_pieces" then
		return texts.Collection(call.on) .. ": add_file_in_pieces(" .. watching.list_text(property_watched.texts.Property)(call.given) .. ")" .. watching.result_text(file_watched.texts.Writing)(call.result)
	else
		return texts.Collection(call.on) .. ": list_property_names()" .. watching.result_text(watching.list_text(watching.quoted))(call.result)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
