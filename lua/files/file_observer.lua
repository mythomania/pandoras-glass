-- From lua/files/file.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local file = require("files.file")
local results = require("results")
local call_observer = require("call_observer")
local property = require("search.property")
local property_observer = require("search.property_observer")

--: Place = OneOf("File.read", "File.read_part", "File.replace", "FileContentWriter.write", "TextContains.text", "TextEquals.text", "TextProperty.text", "UnreadText.read")
--: FileContentWriter_write = { does = "file.FileContentWriter.write", on = file.FileContentWriter, given = call_observer.ObservedContent, result = Optional(results.Result(results.NoValue)) }
--: FileContentWriter_finish = { does = "file.FileContentWriter.finish", on = file.FileContentWriter, result = Optional(results.Result(file.File)) }
--: FileContentWriter_cancel = { does = "file.FileContentWriter.cancel", on = file.FileContentWriter, result = Optional(results.Result(results.NoValue)) }
--: File_read = { does = "file.File.read", on = file.File, result = Optional(results.Result(call_observer.ObservedContent)) }
--: File_read_part = { does = "file.File.read_part", on = file.File, given = file.Range, result = Optional(results.Result(call_observer.ObservedContent)) }
--: File_replace = { does = "file.File.replace", on = file.File, given = call_observer.ObservedContent, result = Optional(results.Result(file.File)) }
--: File_replace_in_chunks = { does = "file.File.replace_in_chunks", on = file.File, given = file.ExpectedContentSize, result = Optional(results.Result(file.FileContentWriter)) }
--: File_set_is_program = { does = "file.File.set_is_program", on = file.File, given = Boolean, result = Optional(results.Result(file.File)) }
--: File_set_changed_at = { does = "file.File.set_changed_at", on = file.File, given = Number, result = Optional(results.Result(file.File)) }
--: File_delete_everywhere = { does = "file.File.delete_everywhere", on = file.File, result = Optional(results.Result(results.NoValue)) }
--: File_list_properties = { does = "file.File.list_properties", on = file.File, result = Optional(results.Result(List(property_observer.Property))) }
--: File_set_property = { does = "file.File.set_property", on = file.File, given = property_observer.Property, result = Optional(results.Result(results.NoValue)) }
--: File_add_another_property = { does = "file.File.add_another_property", on = file.File, given = property_observer.Property, result = Optional(results.Result(results.NoValue)) }
--: File_remove_property = { does = "file.File.remove_property", on = file.File, given = property_observer.Property, result = Optional(results.Result(results.NoValue)) }
--: Call = OneOf(FileContentWriter_write, FileContentWriter_finish, FileContentWriter_cancel, File_read, File_read_part, File_replace, File_replace_in_chunks, File_set_is_program, File_set_changed_at, File_delete_everywhere, File_list_properties, File_set_property, File_add_another_property, File_remove_property, property_observer.Call)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { FileContentWriter = Optional(Function({ file.FileContentWriter }, {})), File = Optional(Function({ file.File }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local FileContentWriter_originals = weak_map() --: is(FileContentWriter_originals, Map(file.FileContentWriter, file.FileContentWriter))
local File_originals = weak_map() --: is(File_originals, Map(file.File, file.File))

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

function kinds.ExpectedContentSize(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(file.ExpectedContentSize, file.ExpectedContentSize))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ExpectedContentSize(value)
	--: is(value, file.ExpectedContentSize)
	--: returns(String)
	return call_observer.format_record("ExpectedContentSize", call_observer.format_field("size_bytes", call_observer.create_optional_formatter(call_observer.text_from_number)(value.size_bytes)))
end

function kinds.Range(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(file.Range, file.Range))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Range(value)
	--: is(value, file.Range)
	--: returns(String)
	return call_observer.format_record("Range", call_observer.format_field("from_byte", call_observer.text_from_number(value.from_byte)) .. call_observer.format_field("byte_count", call_observer.text_from_number(value.byte_count)))
end

function kinds.FileContentWriter(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(file.FileContentWriter, file.FileContentWriter))
	local function unwrap(value)
		--: is(value, file.FileContentWriter)
		--: returns(file.FileContentWriter)
		return FileContentWriter_originals[value] or value
	end
	local function wrap(value)
		--: is(value, file.FileContentWriter)
		--: returns(file.FileContentWriter)
		local own_write = value.write
		local own_finish = value.finish
		local own_cancel = value.cancel
		local kept = {} --: is(kept, List(file.FileContentWriter))
		local function on() return kept[1] or value end
		local wrapped = {
			write = function(given, told)
			local given_noted = call_observer.create_content_wrapper(keeps(watcher, "FileContentWriter.write")).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_write(call_observer.create_content_wrapper(keeps(watcher, "FileContentWriter.write")).unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "file.FileContentWriter.write", on = on(), given = given_noted, result = result } --: is(call, FileContentWriter_write)
				return call
			end)(told)
		end,
			finish = call_observer.wrap_async_function(own_finish, kinds.File(watcher), watcher.began, function(result)
				local call = { does = "file.FileContentWriter.finish", on = on(), result = result } --: is(call, FileContentWriter_finish)
				return call
			end),
			cancel = call_observer.wrap_async_function(own_cancel, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "file.FileContentWriter.cancel", on = on(), result = result } --: is(call, FileContentWriter_cancel)
				return call
			end),
		} --: is(wrapped, file.FileContentWriter)
		kept[1] = wrapped
		FileContentWriter_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.FileContentWriter(_)
	--: is(_, file.FileContentWriter)
	--: returns(String)
	return "FileContentWriter"
end
function walks.FileContentWriter(value, visitor)
	--: is(value, file.FileContentWriter)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.FileContentWriter
	if take then take(value) end
end

function kinds.File(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(file.File, file.File))
	local function unwrap(value)
		--: is(value, file.File)
		--: returns(file.File)
		return File_originals[value] or value
	end
	local function wrap(value)
		--: is(value, file.File)
		--: returns(file.File)
		local own_read = value.read
		local own_read_part = value.read_part
		local own_replace = value.replace
		local own_replace_in_chunks = value.replace_in_chunks
		local own_set_is_program = value.set_is_program
		local own_set_changed_at = value.set_changed_at
		local own_delete_everywhere = value.delete_everywhere
		local own_list_properties = value.list_properties
		local own_set_property = value.set_property
		local own_add_another_property = value.add_another_property
		local own_remove_property = value.remove_property
		local kept = {} --: is(kept, List(file.File))
		local function on() return kept[1] or value end
		local wrapped = {
			is_same_as = call_observer.wrap_comparison(value.is_same_as, kinds.File(watcher)),
			size_bytes = value.size_bytes,
			changed_at_unix_seconds = value.changed_at_unix_seconds,
			version = value.version,
			is_program = value.is_program,
			unpacked_bytes_before_start = value.unpacked_bytes_before_start,
			data_losses_on_change = value.data_losses_on_change,
			read = call_observer.wrap_async_function(own_read, call_observer.create_content_wrapper(keeps(watcher, "File.read")), watcher.began, function(result)
				local call = { does = "file.File.read", on = on(), result = result } --: is(call, File_read)
				return call
			end),
			read_part = function(given, told)
			local given_noted = kinds.Range(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_read_part(kinds.Range(watcher).unwrap(given), own_told) end, call_observer.create_content_wrapper(keeps(watcher, "File.read_part")), watcher.began, function(result)
				local call = { does = "file.File.read_part", on = on(), given = given_noted, result = result } --: is(call, File_read_part)
				return call
			end)(told)
		end,
			replace = own_replace and function(given, told)
			local given_noted = call_observer.create_content_wrapper(keeps(watcher, "File.replace")).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_replace(call_observer.create_content_wrapper(keeps(watcher, "File.replace")).unwrap(given), own_told) end, kinds.File(watcher), watcher.began, function(result)
				local call = { does = "file.File.replace", on = on(), given = given_noted, result = result } --: is(call, File_replace)
				return call
			end)(told)
		end or nil,
			replace_in_chunks = own_replace_in_chunks and function(given, told)
			local given_noted = kinds.ExpectedContentSize(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_replace_in_chunks(kinds.ExpectedContentSize(watcher).unwrap(given), own_told) end, kinds.FileContentWriter(watcher), watcher.began, function(result)
				local call = { does = "file.File.replace_in_chunks", on = on(), given = given_noted, result = result } --: is(call, File_replace_in_chunks)
				return call
			end)(told)
		end or nil,
			is_size_needed_first = value.is_size_needed_first,
			set_is_program = own_set_is_program and function(given, told)
			local given_noted = call_observer.boolean_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_set_is_program(call_observer.boolean_wrapper.unwrap(given), own_told) end, kinds.File(watcher), watcher.began, function(result)
				local call = { does = "file.File.set_is_program", on = on(), given = given_noted, result = result } --: is(call, File_set_is_program)
				return call
			end)(told)
		end or nil,
			set_changed_at = own_set_changed_at and function(given, told)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_set_changed_at(call_observer.number_wrapper.unwrap(given), own_told) end, kinds.File(watcher), watcher.began, function(result)
				local call = { does = "file.File.set_changed_at", on = on(), given = given_noted, result = result } --: is(call, File_set_changed_at)
				return call
			end)(told)
		end or nil,
			delete_everywhere = own_delete_everywhere and call_observer.wrap_async_function(own_delete_everywhere, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "file.File.delete_everywhere", on = on(), result = result } --: is(call, File_delete_everywhere)
				return call
			end) or nil,
			list_properties = own_list_properties and call_observer.wrap_async_function(own_list_properties, call_observer.create_list_wrapper(kind_property_Property(watcher)), watcher.began, function(result)
				local call = { does = "file.File.list_properties", on = on(), result = result } --: is(call, File_list_properties)
				return call
			end) or nil,
			set_property = own_set_property and function(given, told)
			local given_noted = kind_property_Property(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_set_property(kind_property_Property(watcher).unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "file.File.set_property", on = on(), given = given_noted, result = result } --: is(call, File_set_property)
				return call
			end)(told)
		end or nil,
			add_another_property = own_add_another_property and function(given, told)
			local given_noted = kind_property_Property(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_another_property(kind_property_Property(watcher).unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "file.File.add_another_property", on = on(), given = given_noted, result = result } --: is(call, File_add_another_property)
				return call
			end)(told)
		end or nil,
			remove_property = own_remove_property and function(given, told)
			local given_noted = kind_property_Property(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_remove_property(kind_property_Property(watcher).unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "file.File.remove_property", on = on(), given = given_noted, result = result } --: is(call, File_remove_property)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, file.File)
		kept[1] = wrapped
		File_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.File(value)
	--: is(value, file.File)
	--: returns(String)
	return call_observer.format_record("File", call_observer.format_field("size_bytes", call_observer.create_optional_formatter(call_observer.text_from_number)(value.size_bytes)) .. call_observer.format_field("changed_at_unix_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.changed_at_unix_seconds)) .. call_observer.format_field("version", call_observer.create_optional_formatter(call_observer.quote_text)(value.version)) .. call_observer.format_field("is_program", call_observer.create_optional_formatter(call_observer.text_from_boolean)(value.is_program)) .. call_observer.format_field("unpacked_bytes_before_start", call_observer.create_optional_formatter(call_observer.text_from_number)(value.unpacked_bytes_before_start)) .. call_observer.format_field("data_losses_on_change", call_observer.create_list_formatter(call_observer.text_from_data_loss)(value.data_losses_on_change)) .. call_observer.format_field("is_size_needed_first", call_observer.create_optional_formatter(call_observer.text_from_boolean)(value.is_size_needed_first)))
end
function walks.File(value, visitor)
	--: is(value, file.File)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.File
	if take then take(value) end
end

function M.FileContentWriter(value, watcher)
	--: is(value, file.FileContentWriter)
	--: is(watcher, Watcher)
	--: returns(file.FileContentWriter)
	return kinds.FileContentWriter(watcher).wrap(value)
end

function M.File(value, watcher)
	--: is(value, file.File)
	--: is(watcher, Watcher)
	--: returns(file.File)
	return kinds.File(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "property.UnreadText.read" then
		property_observer.visit(call, property_visitor(visitor))
	elseif call.does == "file.FileContentWriter.write" then
		walks.FileContentWriter(call.on, visitor)
	elseif call.does == "file.FileContentWriter.finish" then
		walks.FileContentWriter(call.on, visitor)
		call_observer.walk_result(walks.File)(call.result, visitor)
	elseif call.does == "file.FileContentWriter.cancel" then
		walks.FileContentWriter(call.on, visitor)
	elseif call.does == "file.File.read" then
		walks.File(call.on, visitor)
	elseif call.does == "file.File.read_part" then
		walks.File(call.on, visitor)
	elseif call.does == "file.File.replace" then
		walks.File(call.on, visitor)
		call_observer.walk_result(walks.File)(call.result, visitor)
	elseif call.does == "file.File.replace_in_chunks" then
		walks.File(call.on, visitor)
		call_observer.walk_result(walks.FileContentWriter)(call.result, visitor)
	elseif call.does == "file.File.set_is_program" then
		walks.File(call.on, visitor)
		call_observer.walk_result(walks.File)(call.result, visitor)
	elseif call.does == "file.File.set_changed_at" then
		walks.File(call.on, visitor)
		call_observer.walk_result(walks.File)(call.result, visitor)
	elseif call.does == "file.File.delete_everywhere" then
		walks.File(call.on, visitor)
	elseif call.does == "file.File.list_properties" then
		walks.File(call.on, visitor)
	elseif call.does == "file.File.set_property" then
		walks.File(call.on, visitor)
	elseif call.does == "file.File.add_another_property" then
		walks.File(call.on, visitor)
	else
		walks.File(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "property.UnreadText.read" then
		return property_observer.to_text(call)
	elseif call.does == "file.FileContentWriter.write" then
		return texts.FileContentWriter(call.on) .. ": write(" .. call_observer.text_from_content(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "file.FileContentWriter.finish" then
		return texts.FileContentWriter(call.on) .. ": finish()" .. call_observer.create_result_formatter(texts.File)(call.result)
	elseif call.does == "file.FileContentWriter.cancel" then
		return texts.FileContentWriter(call.on) .. ": cancel()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "file.File.read" then
		return texts.File(call.on) .. ": read()" .. call_observer.create_result_formatter(call_observer.text_from_content)(call.result)
	elseif call.does == "file.File.read_part" then
		return texts.File(call.on) .. ": read_part(" .. texts.Range(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_content)(call.result)
	elseif call.does == "file.File.replace" then
		return texts.File(call.on) .. ": replace(" .. call_observer.text_from_content(call.given) .. ")" .. call_observer.create_result_formatter(texts.File)(call.result)
	elseif call.does == "file.File.replace_in_chunks" then
		return texts.File(call.on) .. ": replace_in_chunks(" .. texts.ExpectedContentSize(call.given) .. ")" .. call_observer.create_result_formatter(texts.FileContentWriter)(call.result)
	elseif call.does == "file.File.set_is_program" then
		return texts.File(call.on) .. ": set_is_program(" .. call_observer.text_from_boolean(call.given) .. ")" .. call_observer.create_result_formatter(texts.File)(call.result)
	elseif call.does == "file.File.set_changed_at" then
		return texts.File(call.on) .. ": set_changed_at(" .. call_observer.text_from_number(call.given) .. ")" .. call_observer.create_result_formatter(texts.File)(call.result)
	elseif call.does == "file.File.delete_everywhere" then
		return texts.File(call.on) .. ": delete_everywhere()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "file.File.list_properties" then
		return texts.File(call.on) .. ": list_properties()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(property_observer.texts.Property))(call.result)
	elseif call.does == "file.File.set_property" then
		return texts.File(call.on) .. ": set_property(" .. property_observer.texts.Property(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "file.File.add_another_property" then
		return texts.File(call.on) .. ": add_another_property(" .. property_observer.texts.Property(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	else
		return texts.File(call.on) .. ": remove_property(" .. property_observer.texts.Property(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
