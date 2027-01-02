-- Reads properties from inside many files, such as the length of videos, for the columns of lists. Takes them from a search index if one
-- has them, and otherwise reads a few files at a time and caches the result.
--
-- What an index has isn't saved here too. A cache that was saved by another version of the reader, or for other properties, is ignored.
local file_search = require("files.file_search")
local files = require("files.file")
local property = require("search.property")
local index_protocol = require("search.index_protocol")

local M = {}

--: local Property = property.Property
local SchedulingEventLoop = {} --: is_interface(SchedulingEventLoop)
function SchedulingEventLoop.now_ms()
	--: returns(Number)
end
function SchedulingEventLoop.schedule(handler, time_ms)
	--: is(handler, Function({}, {})); is(time_ms, Optional(Number))
	--: returns()
end
-- version_tag: Changes whenever the file changes.
--: FileNameAndVersion = {
--:   name = String,
--:   version_tag = String,
--: }
-- read(): Returns what was last passed to write, also after a restart, or nil.
local PropertyCacheStorage = {} --: is_interface(PropertyCacheStorage)
function PropertyCacheStorage.read()
	--: returns(Optional(String))
end
function PropertyCacheStorage.write(cache_content)
	--: is(cache_content, String)
	--: returns()
end
-- reader: The same as for the search, so that the values are the same everywhere.
-- property_names: Other properties aren't cached.
-- find_file(folder_address, name, callback): Called when it is the turn of this file. Calls back with nil if there is no such file any
--   more.
-- max_cached_files: In memory. Beyond that, the folders that weren't used for the longest time are forgotten.
-- read_indexed_properties(folder_address, files, callback): Calls back with the properties by the index in files, for those that an index
--   has read in this version with this reader, or with nil if no index contains the folder. nil if there are no indexes.
-- cache_storage: nil to keep nothing across restarts.
--: PropertyCacheOptions = {
--:   event_loop = SchedulingEventLoop,
--:   reader = file_search.PropertyReader,
--:   property_names = List(String),
--:   find_file = Function({ String, String, Function({ Optional(files.File) }, {}) }, {}),
--:   max_concurrent_reads = Number,
--:   max_cached_files = Number,
--:   read_indexed_properties = Optional(Function({ String, List(FileNameAndVersion), Function({ Optional(Map(Number, List(Property))) }, {}) }, {})),
--:   cache_storage = Optional(PropertyCacheStorage),
--:   max_saved_files = Number,
--: }
--: is_data_type(PropertyCacheOptions)
-- origin: "index": from an index. "read": read here. "saved": read before a restart, and no index was asked about it since. "failed": it
--   couldn't be read.
--: CachedProperties = {
--:   version_tag = String,
--:   properties = List(Property),
--:   origin = String,
--: }
-- last_use_number: Higher if the folder was used later.
--: CachedFolder = {
--:   files = Map(String, CachedProperties),
--:   file_count = Number,
--:   last_use_number = Number,
--: }
-- is_index_check: The properties are known, and the index is only asked whether it has them too, so that they needn't be saved here.
--: PropertyRequest = {
--:   request_id = String,
--:   folder_address = String,
--:   name = String,
--:   version_tag = String,
--:   callback = Function({}, {}),
--:   is_first = Boolean,
--:   is_index_check = Boolean,
--:   is_started = Boolean,
--: }
-- find_cached_properties(folder_address, name, version_tag): Returns an empty list if the file has none of the properties or can't be read,
--   which isn't tried again, or nil if they aren't known.
-- request_properties(folder_address, name, version_tag, callback, is_first): Calls back once the properties are known, unless they already
--   are or were requested before. is_first: Before all other requests, for files that the user looks at.
-- cancel_queued_reads(): Files that are being read are still cached.
--: FilePropertyCache = {
--:   find_cached_properties = Function({ String, String, String }, { Optional(List(Property)) }),
--:   request_properties = Function({ String, String, String, Function({}, {}), Boolean }, {}),
--:   cancel_queued_reads = Function({}, {}),
--: }

local NO_PROPERTIES = {} --: is(NO_PROPERTIES, List(Property))
-- The first text of the saved cache. Has to change with the format.
local CACHE_FORMAT = "read values 1"
local FILES_PER_INDEX_REQUEST, SAVE_DELAY_MS = 256, 5000

function M.create_file_property_cache(options)
	--: is(options, PropertyCacheOptions)
	--: returns(FilePropertyCache)
	local event_loop, reader, read_indexed_properties, cache_storage = options.event_loop, options.reader, options.read_indexed_properties, options.cache_storage
	local is_property_name = {} --: is(is_property_name, Set(String))
	for _, name in ipairs(options.property_names) do is_property_name[name] = true end
	local reader_version = reader.reader_version .. "\0" .. table.concat(options.property_names, " ")
	local folder_by_address, cached_file_count, last_use_number = {}, 0, 0 --: is(folder_by_address, Map(String, CachedFolder))
	local is_loaded, is_saving = cache_storage == nil, false
	local request_by_id = {} --: is(request_by_id, Map(String, PropertyRequest))
	-- urgent_requests is used from its end, other_requests from next_other_index.
	local urgent_requests, other_requests, next_other_index, running_read_count = {}, {}, 1, 0 --: is(urgent_requests, List(PropertyRequest)); is(other_requests, List(PropertyRequest))
	-- cancel_count: To not read a file that was requested before the last call of cancel_queued_reads when the index responds.
	local index_requests_by_folder, is_index_request_scheduled, cancel_count = {}, false, 0 --: is(index_requests_by_folder, Map(String, List(PropertyRequest)))

	local function select_properties(listed_properties)
		--: is(listed_properties, List(Property))
		--: returns(List(Property))
		local properties = {} --: is(properties, List(Property))
		for _, listed_property in ipairs(listed_properties) do if is_property_name[listed_property.name] then properties[#properties + 1] = listed_property end end
		return properties
	end

	local function use_folder(folder_address)
		--: is(folder_address, String)
		--: returns(CachedFolder)
		local folder = folder_by_address[folder_address] or { files = {}, file_count = 0, last_use_number = 0 } --: is(folder, CachedFolder)
		last_use_number = last_use_number + 1
		folder.last_use_number = last_use_number
		folder_by_address[folder_address] = folder
		return folder
	end

	local function list_folders_by_use()
		--: returns(List(String))
		local folder_addresses = {} --: is(folder_addresses, List(String))
		for folder_address in pairs(folder_by_address) do folder_addresses[#folder_addresses + 1] = folder_address end
		table.sort(folder_addresses, function(a, b)
			local folder, other_folder = folder_by_address[a], folder_by_address[b]
			return (folder and folder.last_use_number or 0) < (other_folder and other_folder.last_use_number or 0)
		end)
		return folder_addresses
	end

	local function load_cache()
		--: returns()
		is_loaded = true
		local bytes = cache_storage and cache_storage.read()
		local texts = bytes and index_protocol.decode_texts(bytes) or {}
		if texts[1] ~= CACHE_FORMAT or texts[2] ~= reader_version then return end
		local text_reader = index_protocol.create_reader(texts, 3)
		for _ = 1, text_reader.read_next_number() do
			local cached_folder = use_folder(text_reader.read_next_text())
			for _ = 1, text_reader.read_next_number() do
				local name, version_tag = text_reader.read_next_text(), text_reader.read_next_text()
				cached_folder.files[name] = { version_tag = version_tag, properties = text_reader.read_next_properties(), origin = "saved" }
				cached_folder.file_count, cached_file_count = cached_folder.file_count + 1, cached_file_count + 1
			end
		end
	end

	-- Saves the folders that were used last, up to max_saved_files files.
	local function save_cache()
		--: returns()
		is_saving = false
		if not cache_storage then return end
		local texts, folder_addresses, remaining_file_count, saved_folder_count = { CACHE_FORMAT, reader_version, "" }, list_folders_by_use(), options.max_saved_files, 0 --: is(texts, List(String))
		for i = #folder_addresses, 1, -1 do
			local folder_address = folder_addresses[i] or ""
			local folder = folder_by_address[folder_address]
			local file_names = {} --: is(file_names, List(String))
			for name, entry in pairs(folder and folder.files or {}) do
				if (entry.origin == "read" or entry.origin == "saved") and #file_names < remaining_file_count then file_names[#file_names + 1] = name end
			end
			if #file_names == 0 or not folder then continue end
			remaining_file_count, saved_folder_count = remaining_file_count - #file_names, saved_folder_count + 1
			texts[#texts + 1], texts[#texts + 2] = folder_address, tostring(#file_names)
			for _, name in ipairs(file_names) do
				local entry = folder.files[name]
				if not entry then continue end
				texts[#texts + 1], texts[#texts + 2] = name, entry.version_tag
				index_protocol.append_properties(texts, entry.properties)
			end
		end
		texts[3] = tostring(saved_folder_count)
		cache_storage.write(index_protocol.encode_texts(texts))
	end
	local function schedule_save()
		--: returns()
		if is_saving or not cache_storage then return end
		is_saving = true
		event_loop.schedule(save_cache, event_loop.now_ms() + SAVE_DELAY_MS)
	end

	local function cache_properties(folder_address, name, version_tag, properties, origin)
		--: is(folder_address, String); is(name, String); is(version_tag, String); is(properties, List(Property)); is(origin, String)
		--: returns()
		local folder = use_folder(folder_address)
		local previous_entry = folder.files[name]
		if not previous_entry then folder.file_count, cached_file_count = folder.file_count + 1, cached_file_count + 1 end
		folder.files[name] = { version_tag = version_tag, properties = properties, origin = origin }
		if origin == "read" or previous_entry and (previous_entry.origin == "read" or previous_entry.origin == "saved") then schedule_save() end
		if cached_file_count <= options.max_cached_files then return end
		for _, other_address in ipairs(list_folders_by_use()) do
			local other_folder = folder_by_address[other_address]
			if other_address == folder_address or not other_folder then continue end
			folder_by_address[other_address], cached_file_count = nil, cached_file_count - other_folder.file_count
			if cached_file_count <= options.max_cached_files * 0.75 then break end
		end
	end

	local function find_entry(folder_address, name, version_tag)
		--: is(folder_address, String); is(name, String); is(version_tag, String)
		--: returns(Optional(CachedProperties))
		if not is_loaded then load_cache() end
		local folder = folder_by_address[folder_address]
		local entry = folder and folder.files[name]
		if not folder or not entry or entry.version_tag ~= version_tag then return nil end
		last_use_number = last_use_number + 1
		folder.last_use_number = last_use_number
		return entry
	end

	local start_next_reads
	local function start_read(request)
		--: is(request, PropertyRequest)
		--: returns()
		local function finish_read(properties, origin)
			--: is(properties, List(Property)); is(origin, String)
			--: returns()
			cache_properties(request.folder_address, request.name, request.version_tag, properties, origin)
			request_by_id[request.request_id] = nil
			running_read_count = running_read_count - 1
			request.callback()
			start_next_reads()
		end
		running_read_count = running_read_count + 1
		options.find_file(request.folder_address, request.name, function(file)
			if not file then return finish_read(NO_PROPERTIES, "failed") end
			reader.read_properties(file, request.name, function(read_result) if read_result.discriminator == "done" then finish_read(select_properties(read_result.value or NO_PROPERTIES), "read") else finish_read(NO_PROPERTIES, "failed") end end)
		end)
	end
	start_next_reads = function()
		--: returns()
		while running_read_count < options.max_concurrent_reads do
			local request = table.remove(urgent_requests)
			if not request then
				request = other_requests[next_other_index]
				if not request then
					other_requests, next_other_index = {}, 1
					return
				end
				next_other_index = next_other_index + 1
			end
			-- A request can be in both lists, if it became urgent while it was waiting.
			if request_by_id[request.request_id] == request and not request.is_started then
				request.is_started = true
				start_read(request)
			end
		end
	end

	local function request_indexed_properties()
		--: returns()
		is_index_request_scheduled = false
		local requests_by_folder, read_indexed = index_requests_by_folder, read_indexed_properties
		index_requests_by_folder = {}
		if not read_indexed then return end
		for folder_address, folder_requests in pairs(requests_by_folder) do
			for first_index = 1, #folder_requests, FILES_PER_INDEX_REQUEST do
				local requests, files_and_versions, cancel_count_before = {}, {}, cancel_count --: is(requests, List(PropertyRequest)); is(files_and_versions, List(FileNameAndVersion))
				for i = first_index, math.min(#folder_requests, first_index + FILES_PER_INDEX_REQUEST - 1) do
					local request = folder_requests[i]
					if request then requests[#requests + 1], files_and_versions[#files_and_versions + 1] = request, { name = request.name, version_tag = request.version_tag } end
				end
				read_indexed(folder_address, files_and_versions, function(found_properties)
					for i, request in ipairs(requests) do
						local properties = found_properties and found_properties[i]
						if request.is_index_check then
							local entry = find_entry(request.folder_address, request.name, request.version_tag)
							if properties and entry and entry.origin ~= "index" then
								entry.origin = "index"
								schedule_save()
							end
						elseif request_by_id[request.request_id] ~= request then continue
						elseif properties then
							cache_properties(request.folder_address, request.name, request.version_tag, select_properties(properties), "index")
							request_by_id[request.request_id] = nil
							request.callback()
						elseif cancel_count_before ~= cancel_count then request_by_id[request.request_id] = nil
						elseif request.is_first then urgent_requests[#urgent_requests + 1] = request
						else other_requests[#other_requests + 1] = request end
					end
					start_next_reads()
				end)
			end
		end
	end
	local function schedule_index_request(request)
		--: is(request, PropertyRequest)
		--: returns()
		local folder_requests = index_requests_by_folder[request.folder_address] or {} --: is(folder_requests, List(PropertyRequest))
		folder_requests[#folder_requests + 1] = request
		index_requests_by_folder[request.folder_address] = folder_requests
		if is_index_request_scheduled then return end
		is_index_request_scheduled = true
		event_loop.schedule(request_indexed_properties, event_loop.now_ms())
	end

	local property_cache = { find_cached_properties = function(folder_address, name, version_tag)
		local entry = find_entry(folder_address, name, version_tag)
		return entry and entry.properties
	end, request_properties = function(folder_address, name, version_tag, callback, is_first)
		local entry = find_entry(folder_address, name, version_tag)
		if entry then
			if entry.origin == "saved" then
				entry.origin = "read"
				if read_indexed_properties then schedule_index_request({ request_id = "", folder_address = folder_address, name = name, version_tag = version_tag, callback = callback, is_first = false, is_index_check = true, is_started = false }) end
			end
			return
		end
		local request_id = folder_address .. "\0" .. name
		local earlier_request = request_by_id[request_id]
		if earlier_request and earlier_request.version_tag == version_tag then
			-- If the index is still being asked, is_first takes effect when it responds.
			if not is_first or earlier_request.is_first then return end
			earlier_request.is_first = true
			for i = next_other_index, #other_requests do
				if other_requests[i] == earlier_request then
					urgent_requests[#urgent_requests + 1] = earlier_request
					start_next_reads()
					break
				end
			end
			return
		end
		local request = { request_id = request_id, folder_address = folder_address, name = name, version_tag = version_tag, callback = callback, is_first = is_first, is_index_check = false, is_started = false } --: is(request, PropertyRequest)
		request_by_id[request_id] = request
		if read_indexed_properties then return schedule_index_request(request) end
		if is_first then urgent_requests[#urgent_requests + 1] = request else other_requests[#other_requests + 1] = request end
		start_next_reads()
	end, cancel_queued_reads = function()
		cancel_count = cancel_count + 1
		for _, request in ipairs(urgent_requests) do if request_by_id[request.request_id] == request then request_by_id[request.request_id] = nil end end
		for i = next_other_index, #other_requests do
			local request = other_requests[i]
			if request and request_by_id[request.request_id] == request then request_by_id[request.request_id] = nil end
		end
		for _, folder_requests in pairs(index_requests_by_folder) do
			for i = #folder_requests, 1, -1 do
				local request = folder_requests[i]
				if request and not request.is_index_check then
					if request_by_id[request.request_id] == request then request_by_id[request.request_id] = nil end
					table.remove(folder_requests, i)
				end
			end
		end
		urgent_requests, other_requests, next_other_index = {}, {}, 1
	end } --: is(property_cache, FilePropertyCache)
	return property_cache
end

M.SchedulingEventLoop = SchedulingEventLoop
M.PropertyCacheStorage = PropertyCacheStorage
return M
