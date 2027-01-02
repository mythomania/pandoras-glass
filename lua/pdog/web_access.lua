-- Decides what may be loaded from the web by itself, such as the pictures of a document. docs/web_access.md has the design.
--
--   web_access.properties(address, kind) -> what conditions apply to; nil if it's no http: or https: address. web_access.fits(rule, properties) -> whether all conditions of an pdog.web_rules' Rule match
--   web_access.new({ settings, allow, files, saving, path, log }) -> an Access
--     settings() -> pdog.web_rules' Settings for everything. allow(rule) -> why it can't be added to them, or nil. path: the file for those of single files and folders
--   Access:
--     may(path, address, kind): path: the file that wants it, or nil: only the rules for everything apply
--     allow(path, scope, address, done): scope: "file": everything in this file; "folder": the same for all files in its folder and below it; "host": this host for all files; "everything". done(why): why is nil once it's
--       saved. It applies at once
--     has_own(path): whether there are rules for this file or a folder that it's in. forget(path, done): removes these
--     changes: a reader is told of any change
-- Files and folders are known by their identity on the disk, and by their last path if that doesn't exist any more, as many programs save a file by replacing it.
local addresses = require("net.urls")
local changes = require("object_store.change_tracking")
local json = require("web.json")
local on_disk = require("files.file_system")
local rules = require("pdog.web_rules")
local savings = require("files.save_queue")
local property = require("search.property")
local scopes = require("pdog.web_scopes")

local M = {}

--: local Json = json.Json
--: local Rule = rules.Rule
--: local Settings = rules.Settings
--: local Kind = rules.Kind
--: local Scope = scopes.Scope
--: local Done = scopes.Done
-- written_block: what `block` was in the file, which is written back, as it can have mistakes and nothing here changes it.
--: Entry = { is_folder = Boolean, path = String, device = Number, number = Number, born = String, allow = List(Rule), block = List(Rule), written_block = Optional(Json) }
--: Access = { may = Function({ Optional(String), String, Kind }, { Boolean }), allow = Function({ Optional(String), Scope, String, Done }, {}), has_own = Function({ String }, { Boolean }), forget = Function({ String, Done }, {}), changes = changes.ChangeLog }
--: Options = { settings = Function({}, { Settings }), allow = Function({ Rule }, { Optional(String) }), files = on_disk.FileSystem, saving = savings.SaveQueue, path = String, log = Function({ String }, {}) }
--: is_data_type(Options)

function M.properties(text, kind)
	--: is(text, String); is(kind, Kind)
	--: returns(Optional(List(property.Property)))
	local address, out = addresses.parse_url(text), {} --: is(out, List(property.Property))
	if not address or address.host == "" or address.scheme ~= "https" and address.scheme ~= "http" then return nil end
	local function add(name, value)
		--: is(name, String); is(value, String)
		--: returns()
		out[#out + 1] = { discriminator = "text", name = name, text = value }
	end
	add("scheme", address.scheme)
	add("host", address.host)
	add("kind", kind)
	local domain = address.host --: is(domain, Optional(String))
	while domain do
		add("domain", domain)
		-- The numbers of an address have nothing above them.
		domain = not address.host:find("^[%d.]+$") and not address.host:find(":", 1, true) and domain:match("^[^.]+%.(.+)$") or nil
	end
	add("path", "/")
	for at in address.path:gmatch("()/") do if tonumber(at) ~= 1 then add("path", address.path:sub(1, (tonumber(at) or 1) - 1)) end end
	if address.path ~= "/" then add("path", address.path) end
	return out
end

function M.fits(rule, properties)
	--: is(rule, Rule); is(properties, List(property.Property))
	--: returns(Boolean)
	local conditions = {} --: is(conditions, List(property.Condition))
	for name, text in pairs(rule) do conditions[#conditions + 1] = { discriminator = "text is", name = name, text = text } end
	return property.matches_conditions(properties, conditions, nil) == true
end

local function any(rules, properties)
	--: is(rules, List(Rule)); is(properties, List(property.Property))
	--: returns(Boolean)
	for _, one in ipairs(rules) do if M.fits(one, properties) then return true end end
	return false
end

local function text_of(value)
	--: is(value, Optional(Json))
	--: returns(Optional(String))
	return type(value) == "string" and value or nil
end
local function number_of(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Number))
	return type(value) == "number" and value or nil
end

function M.new(o)
	--: is(o, Options)
	--: returns(Access)
	local entries, noted = {}, changes.create_change_log() --: is(entries, List(Entry))
	local text = o.saving.read(o.path)
	local value = text and json.parse_surrogateescape(text)
	if type(value) == "table" and value.discriminator == "list" then
		for _, one in ipairs(value.items) do
			if type(one) ~= "table" or one.discriminator ~= "object" then continue end
			local f = one.fields
			local path, device, number, born = text_of(f.path), number_of(f.device), number_of(f.number), text_of(f.born)
			local function wrong(why)
				--: is(why, String)
				--: returns()
				o.log("web_access: " .. (path or "?") .. ": " .. why)
			end
			if path and device and number and born then entries[#entries + 1] = { is_folder = f.is_folder == true, path = path, device = device, number = number, born = born, allow = rules.read_rules(f.allow, wrong), block = rules.read_blocks(f.block, wrong), written_block = f.block } end
		end
	elseif text then o.log("can't read " .. o.path) else end

	local function save(done)
		--: is(done, Done)
		--: returns()
		local items = {} --: is(items, List(Json))
		for i, one in ipairs(entries) do
			items[i] = { discriminator = "object", fields = { is_folder = one.is_folder, path = one.path, device = one.device, number = one.number, born = one.born, allow = rules.rules_json(one.allow), block = one.written_block or rules.rules_json(one.block) } }
		end
		local all = { discriminator = "list", items = items } --: is(all, Json)
		o.saving.replace(o.path, json.serialize_surrogateescape(all), function(ok, why) done(not ok and (why or "it can't be written") or nil) end)
	end
	local function log_failure(why) if why then o.log("can't save what may be loaded from the web: " .. why) end end
	--: is(log_failure, Done)

	-- The entry for what is at this path, which is brought up to date if that was moved or replaced.
	local function find(path, is_folder)
		--: is(path, String); is(is_folder, Boolean)
		--: returns(Optional(Entry))
		local has_any = false
		for _, one in ipairs(entries) do has_any = has_any or one.is_folder == is_folder end
		local status = has_any and o.files.status(path)
		if not status then return nil end
		local at_path = nil --: is(at_path, Optional(Entry))
		for _, one in ipairs(entries) do
			if one.is_folder ~= is_folder then continue end
			if one.device == status.device_id and one.number == status.inode_number and one.born == status.birth_time then
				if one.path ~= path then
					one.path = path
					save(log_failure)
				end
				return one
			end
			if one.path == path then at_path = one end
		end
		if at_path then
			at_path.device, at_path.number, at_path.born = status.device_id, status.inode_number, status.birth_time
			save(log_failure)
		end
		return at_path
	end
	local function real(path)
		--: is(path, String)
		--: returns(String)
		return o.files.realpath(path) or path
	end
	-- Those for the file and all folders above it.
	local function all_for(given)
		--: is(given, String)
		--: returns(List(Entry))
		local path, out = real(given), {} --: is(out, List(Entry))
		out[1] = find(path, false)
		local folder = path:match("^(.*)/[^/]*$")
		while folder do
			out[#out + 1] = find(folder == "" and "/" or folder, true)
			folder = folder:match("^(.*)/[^/]*$")
		end
		return out
	end

	local own = { may = function(path, address, kind)
		noted:record_read("*")
		local properties, settings = M.properties(address, kind), o.settings()
		if not properties or any(settings.block, properties) then return false end
		local is_allowed = any(settings.allow, properties)
		for _, one in ipairs(path and all_for(path) or {}) do
			if any(one.block, properties) then return false end
			is_allowed = is_allowed or any(one.allow, properties)
		end
		return is_allowed
	end, allow = function(given, scope, address, done)
		if scope == "host" or scope == "everything" then
			local read = addresses.parse_url(address)
			local rule = {} --: is(rule, Rule)
			if scope == "host" then
				if not read then return done("it isn't a URL") end
				rule.host = read.host
			end
			local why = o.allow(rule)
			noted:record_change("*")
			return done(why)
		end
		if not given then return done("it isn't a file on this computer") end
		local path, is_folder = real(given), scope == "folder"
		if is_folder then
			path = path:match("^(.*)/[^/]*$") or ""
			if path == "" then path = "/" end
		end
		local entry, status = find(path, is_folder), o.files.status(path)
		if not status then return done("it no longer exists") end
		if entry then entry.allow = { {} }
		else
			local new = { is_folder = is_folder, path = path, device = status.device_id, number = status.inode_number, born = status.birth_time, allow = { {} }, block = {} } --: is(new, Entry)
			entries[#entries + 1] = new
		end
		save(done)
		noted:record_change("*")
	end, has_own = function(path)
		noted:record_read("*")
		return #all_for(path) > 0
	end, forget = function(path, done)
		local gone, left = {}, {} --: is(gone, Set(Entry)); is(left, List(Entry))
		for _, one in ipairs(all_for(path)) do gone[one] = true end
		for _, one in ipairs(entries) do if not gone[one] then left[#left + 1] = one end end
		entries = left
		save(done)
		noted:record_change("*")
	end, changes = noted } --: is(own, Access)
	return own
end

return M
