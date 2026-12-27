-- Decides what may be loaded from the web by itself, such as the pictures of a document. docs/web_access.md has the design.
--
--   web_access.properties(address, kind) -> what conditions apply to; nil if it's no http: or https: address. web_access.fits(rule, properties) -> whether all conditions of an everything.web_rules' Rule match
--   web_access.new({ settings, change, files, saving, path, log }) -> an Access
--     settings() -> everything.web_rules' Settings for everything. change(f) -> why they can't be changed, or nil; f(settings) changes them. path: the file for those of single files and folders
--   Access:
--     may(path, address, kind): path: the file that wants it, or nil: only the rules for everything apply
--     allow(path, scope, address, done): scope: "file": everything in this file; "folder": the same for all files in its folder and below it; "host": this host for all files; "everything". done(why): why is nil once it's
--       saved. It applies at once
--     has_own(path): whether there are rules for this file or a folder that it's in. forget(path, done): removes these
--     changes: a reader is told of any change
-- Files and folders are known by their identity on the disk, and by their last path if that doesn't exist any more, as many programs save a file by replacing it.
local addresses = require("net.addresses")
local changes = require("things.changes")
local json = require("web.json")
local on_disk = require("files.on_disk")
local rules = require("everything.web_rules")
local savings = require("files.saving")
local property = require("finding.property")
local scopes = require("everything.web_scopes")

local M = {}

--: local Json = json.Json
--: local Rule = rules.Rule
--: local Settings = rules.Settings
--: local Kind = rules.Kind
--: local Scope = scopes.Scope
--: local Done = scopes.Done
-- written_block: what `block` was in the file, which is written back, as it can have mistakes and nothing here changes it.
--: Entry = { is_folder = Boolean, path = String, device = Number, number = Number, born = String, allow = List(Rule), block = List(Rule), written_block = Optional(Json) }
--: Access = { may = Function({ Optional(String), String, Kind }, { Boolean }), allow = Function({ Optional(String), Scope, String, Done }, {}), has_own = Function({ String }, { Boolean }), forget = Function({ String, Done }, {}), changes = changes.Changes }
--: Options = { settings = Function({}, { Settings }), change = Function({ Function({ Settings }, {}) }, { Optional(String) }), files = on_disk.Files, saving = savings.Saving, path = String, log = Function({ String }, {}) }

function M.properties(text, kind)
	--: is(text, String); is(kind, Kind)
	local address, out = addresses.read(text), {} --: is(out, List(property.Property))
	if not address or address.host == "" or address.scheme ~= "https" and address.scheme ~= "http" then return nil end
	local function add(name, value)
		--: is(name, String); is(value, String)
		out[#out + 1] = { is = "text", name = name, text = value }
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
--: is_function(M.properties, { String, Kind }, { Optional(List(property.Property)) })

function M.fits(rule, properties)
	--: is(rule, Rule); is(properties, List(property.Property))
	local conditions = {} --: is(conditions, List(property.Condition))
	for name, text in pairs(rule) do conditions[#conditions + 1] = { is = "text is", name = name, text = text } end
	return property.fits(properties, conditions, nil) == true
end
--: is_function(M.fits, { Rule, List(property.Property) }, { Boolean })

local function any(rules, properties)
	--: is(rules, List(Rule)); is(properties, List(property.Property))
	for _, one in ipairs(rules) do if M.fits(one, properties) then return true end end
	return false
end
--: is_function(any, { List(Rule), List(property.Property) }, { Boolean })

local function text_of(value) return type(value) == "string" and value or nil end
--: is_function(text_of, { Optional(Json) }, { Optional(String) })
local function number_of(value) return type(value) == "number" and value or nil end
--: is_function(number_of, { Optional(Json) }, { Optional(Number) })

function M.new(o)
	--: is(o, Options)
	local entries, noted = {}, changes.new() --: is(entries, List(Entry))
	local text = o.saving.read(o.path)
	local value = text and json.read_any(text)
	if type(value) == "table" and value.is == "list" then
		for _, one in ipairs(value.items) do
			if type(one) ~= "table" or one.is ~= "object" then continue end
			local f = one.fields
			local path, device, number, born = text_of(f.path), number_of(f.device), number_of(f.number), text_of(f.born)
			local function wrong(why) o.log("web_access: " .. (path or "?") .. ": " .. why) end
			--: is_function(wrong, { String }, {})
			if path and device and number and born then entries[#entries + 1] = { is_folder = f.is_folder == true, path = path, device = device, number = number, born = born, allow = rules.read_rules(f.allow, wrong), block = rules.read_blocks(f.block, wrong), written_block = f.block } end
		end
	elseif text then o.log("can't read " .. o.path) else end

	local function save(done)
		--: is(done, Done)
		local items = {} --: is(items, List(Json))
		for i, one in ipairs(entries) do
			items[i] = { is = "object", fields = { is_folder = one.is_folder, path = one.path, device = one.device, number = one.number, born = one.born, allow = rules.rules_json(one.allow), block = one.written_block or rules.rules_json(one.block) } }
		end
		local all = { is = "list", items = items } --: is(all, Json)
		o.saving.replace(o.path, json.write_any(all), function(ok, why) done(not ok and (why or "it can't be written") or nil) end)
	end
	local function log_failure(why) if why then o.log("can't save what may be loaded from the web: " .. why) end end
	--: is(log_failure, Done)

	-- The entry for what is at this path, which is brought up to date if that was moved or replaced.
	local function find(path, is_folder)
		--: is(path, String); is(is_folder, Boolean)
		local has_any = false
		for _, one in ipairs(entries) do has_any = has_any or one.is_folder == is_folder end
		local status = has_any and o.files.status(path)
		if not status then return nil end
		local at_path = nil --: is(at_path, Optional(Entry))
		for _, one in ipairs(entries) do
			if one.is_folder ~= is_folder then continue end
			if one.device == status.device and one.number == status.number and one.born == status.born then
				if one.path ~= path then
					one.path = path
					save(log_failure)
				end
				return one
			end
			if one.path == path then at_path = one end
		end
		if at_path then
			at_path.device, at_path.number, at_path.born = status.device, status.number, status.born
			save(log_failure)
		end
		return at_path
	end
	--: is_function(find, { String, Boolean }, { Optional(Entry) })
	local function real(path)
		--: is(path, String)
		return o.files.realpath(path) or path
	end
	--: is_function(real, { String }, { String })
	-- Those for the file and all folders above it.
	local function all_for(given)
		--: is(given, String)
		local path, out = real(given), {} --: is(out, List(Entry))
		out[1] = find(path, false)
		local folder = path:match("^(.*)/[^/]*$")
		while folder do
			out[#out + 1] = find(folder == "" and "/" or folder, true)
			folder = folder:match("^(.*)/[^/]*$")
		end
		return out
	end
	--: is_function(all_for, { String }, { List(Entry) })

	local own = { may = function(path, address, kind)
		noted:read("*")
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
			local read = addresses.read(address)
			local rule = {} --: is(rule, Rule)
			if scope == "host" then
				if not read then return done("it isn't an address") end
				rule.host = read.host
			end
			local why = o.change(function(settings) settings.allow[#settings.allow + 1] = rule end)
			noted:wrote("*")
			return done(why)
		end
		if not given then return done("it isn't a file on this computer") end
		local path, is_folder = real(given), scope == "folder"
		if is_folder then
			path = path:match("^(.*)/[^/]*$") or ""
			if path == "" then path = "/" end
		end
		local entry, status = find(path, is_folder), o.files.status(path)
		if not status then return done("it isn't there any more") end
		if not entry then
			local new = { is_folder = is_folder, path = path, device = status.device, number = status.number, born = status.born, allow = {}, block = {} } --: is(new, Entry)
			entry, entries[#entries + 1] = new, new
		end
		entry.allow = { {} }
		save(done)
		noted:wrote("*")
	end, has_own = function(path)
		noted:read("*")
		return #all_for(path) > 0
	end, forget = function(path, done)
		local gone, left = {}, {} --: is(gone, Set(Entry)); is(left, List(Entry))
		for _, one in ipairs(all_for(path)) do gone[one] = true end
		for _, one in ipairs(entries) do if not gone[one] then left[#left + 1] = one end end
		entries = left
		save(done)
		noted:wrote("*")
	end, changes = noted } --: is(own, Access)
	return own
end
--: is_function(M.new, { Options }, { Access })

return M
