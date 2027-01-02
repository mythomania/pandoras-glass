-- Which schemas data files have, and what of the web may be loaded.
--
--   schemas({ root, log, state, look, settings, saving, home, path_of }, file_system, memory_allocator, get_current_unix_seconds, find_app_folder_path, get_storage_properties, read_image, network_access) -> data: for pdog.viewers.data. settings(), list(), kept(address): for pdog.device_helpers. loading: pdog.web_loading, or nil without a network
local file_systems = require("files.file_system")
local memories = require("bind.memory")
local app_folders = require("files.app_folders")
local indexed_source = require("search.indexed_source")
local media_sources = require("video.media_source")
local image_readers = require("image.image_reader")
local networks = require("net.network")
local abilities = require("computer.platform_interface")
local data_ways = require("pdog.viewers.data")
local web_loading = require("pdog.web_loading")
local declared_settings = require("pdog.settings_schema")
local looks = require("pdog.appearance")
local own_settings = require("pdog.settings")
local savings = require("files.save_queue")
local schema_settings = require("data.schema_settings")
local web_rule = require("pdog.web_rules")

local MAX_LIST_SIZE = 2 ^ 24

--: Schemas = {
--:   data = data_ways.Schemas,
--:   settings = Function({}, { schema_settings.Settings }),
--:   list = Function({}, { Optional(String) }),
--:   kept = Function({ String }, { Optional(String) }),
--:   loading = Optional(web_loading.Loading),
--: }
--: Options = {
--:   root = String,
--:   log = Function({ String }, {}),
--:   state = String,
--:   look = looks.Looks,
--:   settings = own_settings.Settings,
--:   saving = savings.SaveQueue,
--:   home = String,
--:   path_of = Function({ String }, { Optional(String) }),
--: }
--: is_data_type(Options)

return function(o, file_system, memory_allocator, get_current_unix_seconds, find_app_folder_path, get_storage_properties, read_image, network_access)
	--: is(o, Options)
	--: is(file_system, file_systems.FileSystem); is(memory_allocator, memories.Memory); is(get_current_unix_seconds, Function({}, { Number })); is(find_app_folder_path, Function({ app_folders.AppFolderKind }, { Optional(String), Optional(String) })); is(get_storage_properties, indexed_source.GetStorageProperties); is(read_image, Function({ media_sources.MediaSource, image_readers.ImageReadOptions, image_readers.ImageReadCallback }, { image_readers.Request })); is(network_access, networks.Network)
	local root, log, state, look, settings, saving, home = o.root, o.log, o.state, o.look, o.settings, o.saving, o.home
	local on_disk, hash = { path_of = o.path_of }, require("web.hash")
	-- Which schemas data files have. Those that were downloaded are kept in the cache.
	local schema_files = require("data.schemas")
	local schema_list, schemas_kept = nil, (find_app_folder_path("cache") or state) .. "/schemas"
	local function kept_schema(address) return schemas_kept .. "/" .. hash.hex_from_bytes(hash.sha256(address)) .. ".json" end
	local function read_local_schema(path)
		-- Never a device or a pipe, which a file from somebody else could name.
		local held, why = file_system.open_item_handle(path, true)
		if not held then return nil, why end
		local about, text = held.status(), nil
		if not about or about.file_type ~= "file" then why = "it isn't a regular file" elseif about.size > schema_files.MOST_BYTES then why = "it's too large" else text, why = file_system.read_file(held.path) end
		held.close()
		return text, why
	end
	local fetch_schema = network_access and require("data.schema_fetching")({ create_tcp_connector = network_access.create_tcp_connector, secure = network_access.create_tls_connector, dependencies = network_access.dependencies, most_bytes = schema_files.MOST_BYTES })
		or function(_, _, _, told) told(nil, "downloading isn't supported on this system") end
	local function listed_schemas()
		if not schema_list then
			local packed = file_system.read_file(root .. "/data/schemas/schemastore.txt.gz")
			schema_list = packed and require("inflate")(memory_allocator).decompress(packed, MAX_LIST_SIZE)
		end
		return schema_list
	end
	local function read_kept_schema(address) return saving.read(kept_schema(address)) end
	local function web_rules()
		--: returns(web_rule.Settings)
		local access = settings.now().web_access
		return { allow = access.allow.value, block = access.block.value }
	end
	local function allow(rule)
		local setting, all = settings.now().web_access.allow, { rule }
		for i, one in ipairs(setting.value) do all[i], all[i + 1] = one, rule end
		return settings.change({ setting.create_change(all) })
	end
	-- What the settings say of schemas, as data.schema_settings has it: the same table until they change, which data.schemas needs.
	local read_of = nil --: is(read_of, Optional(declared_settings.Settings))
	local known = { disabled_formats = {}, files = {} } --: is(known, schema_settings.Settings)
	local function schemas_now()
		local now = settings.now()
		if read_of ~= now then
			read_of, known = now, { disabled_formats = {}, files = {} }
			for format, is_on in pairs(now.json_schemas.enabled_by_format) do if not is_on.value then known.disabled_formats[format] = true end end
			for pattern, address in pairs(now.json_schemas.by_file_name.value) do known.files[#known.files + 1] = { pattern = pattern, address = address } end
			table.sort(known.files, function(a, b)
				--: is(a, schema_settings.Association); is(b, schema_settings.Association)
				return a.pattern < b.pattern
			end)
		end
		return known
	end
	local loading = network_access and web_loading.new({ network = network_access, settings = web_rules, allow = allow, files = file_system, saving = saving, now_unix_seconds = get_current_unix_seconds, log = log, state = state, cache = find_app_folder_path("cache"),
		path_of = on_disk.path_of, place_of = get_storage_properties, read_picture = read_image })
	local known_schemas = schema_files.new({ settings = schemas_now, is_downloaded_automatically = loading and loading.may_schema or function() return false end, home_folder_path = home, read_local = read_local_schema, fetch = fetch_schema, list = listed_schemas, read_cached_schema = read_kept_schema, write_cached_schema = function(address, text)
		local ok, why = file_system.create_private_directories(schemas_kept)
		if not ok then return "Can't store the schema: " .. tostring(why) end
		saving.replace(kept_schema(address), text, function(_, trouble) if trouble then log("Can't store the schema: " .. trouble) end end)
		return nil
	end })
	local data = { known = known_schemas, path_of = on_disk.path_of, follow = look.follow, allow = loading and loading.allow_schema or function() return "Pandora's Glass was started without network_access access." end, choose = function(path, address) return settings.change({ settings.now().json_schemas.by_file_name.create_change(schema_files.pattern_of(path), address) }) end, is_chosen = function(path)
		return settings.now().json_schemas.by_file_name.value[schema_files.pattern_of(path)] ~= nil
	end } --: is(data, data_ways.Schemas)
	local out = { data = data, settings = schemas_now, list = listed_schemas, kept = read_kept_schema, loading = loading } --: is(out, Schemas)
	return out
end
