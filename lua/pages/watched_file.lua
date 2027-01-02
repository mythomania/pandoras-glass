-- Shows a file in a pages.document_view and reads it again whenever it changes.
local change_tracking = require("object_store.change_tracking")
local documents = require("documents.document")
local files = require("files.file")
local folders = require("folders.folder")
local html = require("pages.html")
local unsupported_features = require("pages.unsupported_features")
local results = require("results")
local document_view = require("pages.document_view")

local M = {}

--: ReadResult = { source = document_view.Source, data_losses = List(results.DataLoss) }
-- See create_html_reader and create_document_reader.
--: ReadContent = Function({ results.Content(String), results.ResultCallback(ReadResult) }, { results.Operation })
-- max_bytes: larger files aren't shown, as a page needs about a hundred times its size in memory.
--: Options = { event_loop = results.EventLoop, folder = folders.Folder, file_name = String, read = ReadContent, viewed_document = document_view.ViewedDocument, max_bytes = Number }

-- Editors write a file in several steps. The file is read this long after the last one.
local DEBOUNCE_MS = 50

local WatchedFile = {}
WatchedFile.__index = WatchedFile

function M.create_html_reader(event_loop)
	--: is(event_loop, results.EventLoop)
	--: returns(ReadContent)
	return function(content, callback)
		--: is(content, String); is(callback, results.ResultCallback(ReadResult))
		local text, error_message = html.decode_to_utf8(content, nil)
		if not text then return results.deliver_later(event_loop, callback, results.failed(error_message or "its character encoding is unknown")) end
		local read_result = { source = { discriminator = "page", html = text }, data_losses = {} }
		--: is(read_result, ReadResult)
		return results.deliver_later(event_loop, callback, results.success(read_result))
	end
end

function M.create_document_reader(reader, format, create_document_source)
	--: is(reader, documents.DocumentReader); is(format, documents.DocumentFormat); is(create_document_source, Function({ documents.Document }, { document_view.DocumentSource }))
	--: returns(ReadContent)
	return function(content, callback)
		--: is(content, String); is(callback, results.ResultCallback(ReadResult))
		return reader.read_document({ content = content, format = format }, function(result)
			--: is(result, results.Result(results.WithDataLosses(documents.Document)))
			if result.discriminator ~= "done" then return callback(result) end
			local read_result = { source = create_document_source(result.value.value), data_losses = result.value.data_losses }
			--: is(read_result, ReadResult)
			callback(results.success(read_result))
		end)
	end
end

-- Fails if the file is larger than max_bytes. Reads one byte more than that, as not every file knows its size.
local function read_at_most(file, max_bytes, callback)
	--: is(file, files.File); is(max_bytes, Number); is(callback, results.ResultCallback(results.Content(String)))
	--: returns(results.Operation)
	return file.read_part({ from_byte = 0, byte_count = max_bytes + 1 }, function(result)
		--: is(result, results.Result(results.Content(String)))
		if result.discriminator == "done" then if #result.value > max_bytes then return callback(results.failed("it's too large to show")) end else end
		callback(result)
	end)
end

local function reload(self)
	--: is(self, WatchedFile)
	--: returns()
	local options = self.options
	self.needs_reload = false
	if self.reload_operation then
		-- The running operation may have read the old content.
		self.needs_reload = true
		return
	end
	local operation_sequence = results.create_operation_sequence()
	self.reload_operation = operation_sequence.operation
	local function finish(error_message)
		--: is(error_message, Optional(String))
		--: returns()
		self.reload_operation = nil
		if self.is_closed then return end
		if self.needs_reload then return reload(self) end
		if self.error_message ~= error_message then
			self.error_message = error_message
			self.changes:record_change("")
		end
	end
	operation_sequence.set_current_operation(folders.get_entry_by_name(options.folder, options.file_name, function(entry_result)
		--: is(entry_result, results.Result(folders.Entry))
		if entry_result.discriminator ~= "done" then return finish(results.error_message_from_result(entry_result)) end
		local entry = entry_result.value
		if entry.discriminator ~= "file" then return finish(options.file_name .. " isn't a file") end
		if self.is_closed then return finish(nil) end
		operation_sequence.set_current_operation(read_at_most(entry.file, options.max_bytes, function(result)
			--: is(result, results.Result(results.Content(String)))
			if result.discriminator ~= "done" then return finish(results.error_message_from_result(result)) end
			if self.is_closed or self.needs_reload or result.value == self.content then return finish(nil) end
			local content = result.value
			operation_sequence.set_current_operation(options.read(content, function(read_result)
				--: is(read_result, results.Result(ReadResult))
				if read_result.discriminator ~= "done" then return finish(results.error_message_from_result(read_result)) end
				if self.is_closed then return finish(nil) end
				local is_new_version = self.content ~= nil
				self.content, self.data_losses = content, read_result.value.data_losses
				options.viewed_document:set_source(read_result.value.source, is_new_version)
				self.changes:record_change("")
				finish(nil)
			end))
		end))
	end))
end

function M.open(options)
	--: is(options, Options)
	--: returns(WatchedFile)
	local self = setmetatable({ options = options, changes = change_tracking.create_change_log(), reload_operation = nil, subscription = nil, needs_reload = false, is_closed = false, content = nil, error_message = nil, data_losses = {}, change_count = 0 }, WatchedFile)
	--: is(self.reload_operation, Optional(results.Operation)); is(self.subscription, Optional(results.Operation)); is(self.content, Optional(String)); is(self.error_message, Optional(String)); is(self.data_losses, List(results.DataLoss))
	local function schedule_reload()
		self.change_count = self.change_count + 1
		local own_change_count = self.change_count
		options.event_loop.schedule(function() if own_change_count == self.change_count and not self.is_closed then reload(self) end end, options.event_loop.now_ms() + DEBOUNCE_MS)
	end
	local subscribe_to_changes = options.folder.subscribe_to_changes
	if subscribe_to_changes then
		self.subscription = subscribe_to_changes({ on_started = function() schedule_reload() end, on_interrupted = function() end, on_event = function(file_name)
			--: is(file_name, String)
			if file_name == options.file_name then schedule_reload() end
		end })
	end
	reload(self)
	return self
end

-- Returns why the file isn't shown, or why the version shown isn't the newest.
function WatchedFile:get_error_message()
	--: returns(Optional(String))
	self.changes:record_read("")
	return self.error_message
end

function WatchedFile:get_data_losses()
	--: returns(List(results.DataLoss))
	self.changes:record_read("")
	return self.data_losses
end

function WatchedFile:close()
	--: returns()
	self.is_closed = true
	local reload_operation, subscription = self.reload_operation, self.subscription
	if subscription then subscription.cancel() end
	if reload_operation then reload_operation.cancel() end
end

-- Returns a loader for pages.document_view that loads only from this folder and its subfolders. "../" and "/" are refused, links aren't
-- followed, and nothing comes from the network.
function M.create_folder_loader(event_loop, folder, max_bytes)
	--: is(event_loop, results.EventLoop); is(folder, folders.Folder); is(max_bytes, Number)
	--: returns(document_view.LoadResource)
	return function(request, callback)
		--: is(request, unsupported_features.RequestedResource); is(callback, results.ResultCallback(results.Content(String)))
		local function fail(error_message)
			--: is(error_message, String)
			--: returns(results.Operation)
			return results.deliver_later(event_loop, callback, results.failed(error_message))
		end
		local path = request.url:gsub("[?#].*$", "")
		if path:find("^[%w+.-]+:") or path:find("^[/\\]") then return fail(request.url .. " isn't in the document's folder") end
		path = path:gsub("%%(%x%x)", function(hex_digits)
			--: is(hex_digits, String)
			return string.char(tonumber(hex_digits, 16) or 0)
		end)
		local names = {}
		--: is(names, List(String))
		for name in path:gmatch("[^/]+") do
			if name ~= "." then
				if folders.find_name_error(name) or name:find("\\", 1, true) then return fail(request.url .. " isn't in the document's folder") end
				names[#names + 1] = name
			end
		end
		if #names == 0 then return fail("nothing was found at this address") end
		local operation_sequence = results.create_operation_sequence()
		local function open_entry(current_folder, name_index)
			--: is(current_folder, folders.Folder); is(name_index, Number)
			--: returns()
			operation_sequence.set_current_operation(folders.get_entry_by_name(current_folder, names[name_index] or "", function(entry_result)
				--: is(entry_result, results.Result(folders.Entry))
				if entry_result.discriminator ~= "done" then return callback(entry_result) end
				local entry = entry_result.value
				if entry.discriminator == "folder" and name_index < #names then return open_entry(entry, name_index + 1) end
				if entry.discriminator ~= "file" or name_index < #names then return callback(results.failed(request.url .. " isn't a file")) end
				operation_sequence.set_current_operation(read_at_most(entry.file, max_bytes, callback))
			end))
		end
		open_entry(folder, 1)
		return operation_sequence.operation
	end
end

return M
