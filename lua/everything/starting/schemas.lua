-- Which schemas data files have, and what of the web may be loaded.
--
--   schemas({ sys, root, log, state, look, saving, home, path_of }) -> data: for everything.ways.data. list(), kept(address): for everything.device_helpers. loading: everything.web_loading, or nil without a network
return function(o)
	local sys, root, log, state, look, saving, home = o.sys, o.root, o.log, o.state, o.look, o.saving, o.home
	local on_disk, hash = { path_of = o.path_of }, require("web.hash")
	-- Which schemas data files have. Those that were downloaded are kept in the cache.
	local schema_files = require("data.schemas")
	local schema_list, schemas_kept = nil, (sys.own_path("cache") or state) .. "/schemas"
	local function kept_schema(address) return schemas_kept .. "/" .. hash.hex(hash.sha256(address)) .. ".json" end
	local function read_local_schema(path)
		-- Never a device or a pipe, which a file from somebody else could name.
		local held, why = sys.files.hold(path, true)
		if not held then return nil, why end
		local about, text = held.status(), nil
		if not about or about.kind ~= "file" then why = "it isn't an ordinary file" elseif about.size > schema_files.MOST_BYTES then why = "it's too large" else text, why = sys.files.read_file(held.path) end
		held.close()
		return text, why
	end
	local fetch_schema = sys.network and require("data.schema_fetching")({ to = sys.network.to, secure = sys.network.secure, tools = sys.network.tools, most_bytes = schema_files.MOST_BYTES })
		or function(_, _, _, told) told(nil, "downloading isn't supported on this system") end
	local function listed_schemas()
		if not schema_list then
			local packed = sys.files.read_file(root .. "/data/schemas/schemastore.txt.gz")
			schema_list = packed and require("inflate")(sys.memory).decompress(packed)
		end
		return schema_list
	end
	local function read_kept_schema(address) return saving.read(kept_schema(address)) end
	local loading = sys.network and require("everything.web_loading").new({ network = sys.network, settings = function() return look.own().web_access end, change = look.change_web_access, files = sys.files, saving = saving, unix_time = sys.unix_time, log = log, state = state, cache = sys.own_path("cache"),
		path_of = on_disk.path_of, place_of = sys.place_of, read_picture = sys.read_picture })
	local known_schemas = schema_files.new({ settings = look.schemas, may = loading and loading.may_schema or function() return false end, home = home, read_local = read_local_schema, fetch = fetch_schema, list = listed_schemas, kept = read_kept_schema, keep = function(address, text)
		local ok, why = sys.files.make_private(schemas_kept)
		if not ok then return "Can't keep the schema: " .. tostring(why) end
		saving.replace(kept_schema(address), text, function(_, trouble) if trouble then log("Can't keep the schema: " .. trouble) end end)
	end })
	local data_schemas = { known = known_schemas, path_of = on_disk.path_of, follow = look.follow, allow = loading and loading.allow_schema or function() return "This program was started without the network." end, choose = function(path, address) return look.set_schema(schema_files.pattern_of(path), address) end, is_chosen = function(path)
		for _, one in ipairs(look.schemas().files) do if one.pattern == schema_files.pattern_of(path) then return true end end
		return false
	end }
	return { data = data_schemas, list = listed_schemas, kept = read_kept_schema, loading = loading }
end
