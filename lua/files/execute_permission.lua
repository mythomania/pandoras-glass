-- The execute permission of a file, which makes it a program on Unix.
--
--   permissions_with_execute_bits(permission_bits, is_program) -> the permission bits with the execute bit set or removed for user,
--     group and others. Sets it only where the read bit is set
--   has_execute_bit(permission_bits): whether it's set for any of them
--   copy_execute_permission(file_system, original_file_path, new_file_path): the new file gets it if the original has it -> nil, or
--     why not. The other permissions stay as they are
--: local file_systems = require("files.file_system")

local M = {}

-- copy_execute_permission(original_path, new_path): As above, on this computer's disk.
--: CopyExecutePermissionDependency = { copy_execute_permission = Function({ String, String }, { Optional(String) }) }
--: is_data_type(CopyExecutePermissionDependency)

local USER_GROUP_OTHERS_FACTORS = { 64, 8, 1 } --: is(USER_GROUP_OTHERS_FACTORS, List(Number))

function M.permissions_with_execute_bits(permission_bits, is_program)
	--: is(permission_bits, Number); is(is_program, Boolean)
	--: returns(Number)
	local result = 0
	for _, factor in ipairs(USER_GROUP_OTHERS_FACTORS) do
		local class_permissions = math.floor(permission_bits / factor) % 8
		local permissions_without_execute = class_permissions - class_permissions % 2
		result = result + factor * (permissions_without_execute + (is_program and class_permissions >= 4 and 1 or 0))
	end
	return result
end

function M.has_execute_bit(permission_bits)
	--: is(permission_bits, Number)
	--: returns(Boolean)
	for _, factor in ipairs(USER_GROUP_OTHERS_FACTORS) do
		if math.floor(permission_bits / factor) % 2 == 1 then return true end
	end
	return false
end

function M.copy_execute_permission(file_system, original_file_path, new_file_path)
	--: is(file_system, file_systems.FileSystem); is(original_file_path, String); is(new_file_path, String)
	--: returns(Optional(String))
	local original_status = file_system.status(original_file_path)
	-- Without the original there is nothing to copy.
	if not original_status or not M.has_execute_bit(original_status.permission_bits) then return nil end
	local new_status, why_no_status = file_system.status(new_file_path)
	if not new_status then return why_no_status or "the new file can't be found" end
	local is_set, why_not_set = file_system.set_permissions(new_file_path, M.permissions_with_execute_bits(new_status.permission_bits, true))
	return not is_set and (why_not_set or "the execute permission can't be set") or nil
end

return M
