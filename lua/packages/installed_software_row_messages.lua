-- Rows of packages.installed_software_rows as values of library_process.protocol, for carrying them between the process that reads the installed packages and the
-- app. Both ends are this program, so a value that isn't a row raises an error.
local message_values = require("library_process.protocol")
local property = require("search.property")
local rows = require("packages.installed_software_rows")

local M = {}

--: local Value = message_values.Value

local function text_value(value)
	--: is(value, Optional(Value))
	--: returns(String)
	if type(value) ~= "string" then error("not a row: a text is missing", 0) end
	return value
end
local function fields_of(value)
	--: is(value, Optional(Value))
	--: returns(Map(String, Value))
	if type(value) ~= "table" or value.discriminator ~= "fields" then error("not a row: a record is missing", 0) end
	return value.fields
end
local function items_of(value)
	--: is(value, Optional(Value))
	--: returns(List(Value))
	if type(value) ~= "table" or value.discriminator ~= "items" then error("not a row: a list is missing", 0) end
	return value.items
end
local function fields(all)
	--: is(all, Map(String, Value))
	--: returns(Value)
	local value = { discriminator = "fields", fields = all } --: is(value, message_values.Fields)
	return value
end
local function items(all)
	--: is(all, List(Value))
	--: returns(Value)
	local value = { discriminator = "items", items = all } --: is(value, message_values.Items)
	return value
end

local function property_value(one)
	--: is(one, property.Property)
	--: returns(Value)
	local all = { discriminator = one.discriminator, name = one.name } --: is(all, Map(String, Value))
	if one.discriminator == "text" then all.text = one.text
	elseif one.discriminator == "number" then all.number = one.number
	elseif one.discriminator == "time" then all.unix_seconds = one.unix_seconds
	else all.is_true = one.is_true end
	return fields(all)
end
local function read_property(value)
	--: is(value, Value)
	--: returns(property.Property)
	local all = fields_of(value)
	local discriminator, name = text_value(all.discriminator), text_value(all.name)
	local number, seconds, is_true = all.number, all.unix_seconds, all.is_true
	if discriminator == "text" then return { discriminator = "text", name = name, text = text_value(all.text) } end
	if discriminator == "number" and type(number) == "number" then return { discriminator = "number", name = name, number = number } end
	if discriminator == "time" and type(seconds) == "number" then return { discriminator = "time", name = name, unix_seconds = seconds } end
	if discriminator == "yes or no" and type(is_true) == "boolean" then return { discriminator = "yes or no", name = name, is_true = is_true } end
	error("not a row: a property of an unknown kind", 0)
end

local function requirement_value(requirement)
	--: is(requirement, Optional(rows.ChangeRequirement))
	--: returns(Optional(Value))
	if not requirement then return nil end
	return fields({ needs_administrator_rights = requirement.needs_administrator_rights, edited_declaration_name = requirement.edited_declaration_name, needed_restart = requirement.needed_restart })
end
local function read_requirement(value)
	--: is(value, Optional(Value))
	--: returns(Optional(rows.ChangeRequirement))
	if value == nil then return nil end
	local all = fields_of(value)
	local restart, declaration = all.needed_restart, all.edited_declaration_name
	return { needs_administrator_rights = all.needs_administrator_rights == true, edited_declaration_name = type(declaration) == "string" and declaration or nil, needed_restart = type(restart) == "string" and restart or nil }
end

function M.create_row_value(row)
	--: is(row, rows.InstalledSoftwareRow)
	--: returns(Value)
	local properties, paths, required, dependent, processes = {}, {}, {}, {}, {}
	--: is(properties, List(Value)); is(paths, List(Value)); is(required, List(Value)); is(dependent, List(Value)); is(processes, List(Value))
	for i, one in ipairs(row.properties) do properties[i] = property_value(one) end
	for i, path in ipairs(row.installed_file_paths) do paths[i] = path end
	for i, one in ipairs(row.required_software) do required[i] = fields({ software_row_key = one.software_row_key, software_name = one.software_name }) end
	for i, one in ipairs(row.dependent_software) do dependent[i] = fields({ software_row_key = one.software_row_key, software_name = one.software_name }) end
	for i, one in ipairs(row.running_processes) do processes[i] = fields({ process_row_key = one.process_row_key, running_process_name = one.running_process_name }) end
	local change = row.software_change_requirements
	return fields({ key = row.key, name = row.name, properties = items(properties), installed_file_paths = items(paths), required_software = items(required), dependent_software = items(dependent),
		running_processes = items(processes), software_change_requirements = change and fields({ installation_requirement = requirement_value(change.installation_requirement),
			removal_requirement = requirement_value(change.removal_requirement), update_requirement = requirement_value(change.update_requirement) }) or nil })
end

local function read_references(value)
	--: is(value, Optional(Value))
	--: returns(List(rows.SoftwareReference))
	local references = {} --: is(references, List(rows.SoftwareReference))
	for i, one in ipairs(items_of(value)) do
		local all = fields_of(one)
		references[i] = { software_row_key = text_value(all.software_row_key), software_name = text_value(all.software_name) }
	end
	return references
end

function M.read_row_value(value)
	--: is(value, Value)
	--: returns(rows.InstalledSoftwareRow)
	local all = fields_of(value)
	local properties, paths, processes = {}, {}, {} --: is(properties, List(property.Property)); is(paths, List(String)); is(processes, List(rows.RunningProcessReference))
	for i, one in ipairs(items_of(all.properties)) do properties[i] = read_property(one) end
	for i, one in ipairs(items_of(all.installed_file_paths)) do paths[i] = text_value(one) end
	for i, one in ipairs(items_of(all.running_processes)) do
		local process = fields_of(one)
		processes[i] = { process_row_key = text_value(process.process_row_key), running_process_name = text_value(process.running_process_name) }
	end
	local change = nil --: is(change, Optional(rows.SoftwareChangeRequirements))
	local change_value = all.software_change_requirements
	if change_value ~= nil then
		local requirements = fields_of(change_value)
		change = { installation_requirement = read_requirement(requirements.installation_requirement), removal_requirement = read_requirement(requirements.removal_requirement),
			update_requirement = read_requirement(requirements.update_requirement) }
	end
	local row = { key = text_value(all.key), name = text_value(all.name), properties = properties, installed_file_paths = paths, required_software = read_references(all.required_software),
		dependent_software = read_references(all.dependent_software), running_processes = processes, software_change_requirements = change } --: is(row, rows.InstalledSoftwareRow)
	return row
end

-- Texts that are the same for rows that are the same.
function M.describe_row(row)
	--: is(row, rows.InstalledSoftwareRow)
	--: returns(String)
	return message_values.packed({ M.create_row_value(row) })
end

return M
