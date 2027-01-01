-- Implements disks.disk for one disk image file, such as that of a virtual machine, without special privileges.
--
-- Volumes can't be mounted, because that requires the kernel. Nothing here detects that a running virtual machine uses the file, which
-- would damage its files.
local blkid = require("commands.made.blkid")
local process_runner = require("commands.process_runner")
local disks = require("disks.disk")
local partitioning = require("disks.partitioning")
local json = require("web.json")
local mke2fs = require("commands.made.mke2fs")
local mkfs_fat = require("commands.made.mkfs_fat")
local path_capabilities = require("commands.path_capabilities")
local change_plans = require("change_plans.change_plan")
local results = require("results")
local command_queue = require("repositories.command_queue")
local json_schema = require("net.json_schema")
local sfdisk = require("commands.made.sfdisk")
local argument_list = require("commands.argument_list")

-- mkfs_programs_by_format: mke2fs for "ext2", "ext3" and "ext4", mkfs.fat for "vfat". Other formats can't be created.
-- image_file: No other program may write to it in the meantime.
-- disk_name: For the user.
--: ImageFileDependencies = { event_loop = results.EventLoop, sfdisk = process_runner.Program, blkid = process_runner.Program, mkfs_programs_by_format = Map(String, process_runner.Program), working_directory = path_capabilities.PathCapability, image_file = path_capabilities.PathCapability, disk_name = String, image_size_bytes = Number }
-- partition_number: In the partition table. nil for a disk without one.
--: FoundPartition = { partition_number = Optional(Number), partition_fingerprint = String, existing_partition = partitioning.ExistingPartition }
--: PartitionTableContent = { found_partitions = List(FoundPartition), has_partition_table = Boolean, sector_bytes = Number, is_gpt = Boolean }

-- GUIDs of partition types as in disks.udisks, and the numbers of the older partition table (MBR, which sfdisk calls "dos").
local PARTITION_TYPES = { gpt = { windows = "EBD0A0A2-B9E5-4433-87C0-68B6B72699C7", linux = "0FC63DAF-8483-4772-8E79-3D69D8477DE4" }, dos = { windows = "c", linux = "83" } }
-- Limits of FAT, ext2 to ext4, and GPT. GPT allows 36 UTF-16 code units, so the limit in bytes is stricter than necessary for other
-- characters than ASCII.
local MAX_FAT_LABEL_BYTES, MAX_EXT_LABEL_BYTES, MAX_PARTITION_NAME_BYTES = 11, 16, 36

local M = {}

function M.create_image_file_disks(dependencies)
	--: is(dependencies, ImageFileDependencies)
	--: returns(disks.Disks)
	local event_loop, image_file = dependencies.event_loop, dependencies.image_file
	local function create_runner(program)
		--: is(program, process_runner.Program)
		--: returns(command_queue.Runner)
		return command_queue.new({ event_loop = event_loop, program = program, working_directory = dependencies.working_directory, environment = {}, is_busy_message = function(stderr_text) return stderr_text:find("Device or resource busy", 1, true) ~= nil end })
	end
	local sfdisk_runner, blkid_runner = create_runner(dependencies.sfdisk), create_runner(dependencies.blkid)

	-- Returns the tags that blkid finds at a position in the file, such as TYPE, LABEL and UUID.
	local function probe_content(steps, offset_bytes, size_bytes, on_error, continuation)
		--: is(steps, results.OperationSequence)
		--: is(offset_bytes, Number)
		--: is(size_bytes, Number)
		--: is(on_error, Function({ results.ErrorResult }, {}))
		--: is(continuation, Function({ Map(String, String) }, {}))
		--: returns()
		local no_tags = {} --: is(no_tags, Map(String, String))
		command_queue.run_read_only(blkid_runner, steps, blkid.itself.call({ blkid.itself.probe(), blkid.itself.output("export"), blkid.itself.offset(argument_list.text_from_number(offset_bytes)), blkid.itself.size(argument_list.text_from_number(size_bytes)), blkid.itself.path(image_file) }), function(error_result)
			-- blkid(8), "EXIT STATUS": 2 means that nothing was found.
			if error_result.discriminator == "failed" and error_result.error_message == dependencies.blkid.name .. " ended with 2" then return continuation(no_tags) end
			on_error(error_result)
		end, function(output)
			local tags = {} --: is(tags, Map(String, String))
			for key, value in output:gmatch("([%w_]+)=([^\n]*)") do tags[key] = value:gsub("\\(.)", "%1") end
			continuation(tags)
		end)
	end

	local function read_partition_table(steps, on_error, continuation)
		--: is(steps, results.OperationSequence)
		--: is(on_error, Function({ results.ErrorResult }, {}))
		--: is(continuation, Function({ PartitionTableContent }, {}))
		--: returns()
		local found_partitions = {} --: is(found_partitions, List(FoundPartition))
		local function add_partition(partition_number, offset_bytes, size_bytes, partition_name, tags)
			--: is(partition_number, Optional(Number))
			--: is(offset_bytes, Number)
			--: is(size_bytes, Number)
			--: is(partition_name, Optional(String))
			--: is(tags, Map(String, String))
			--: returns()
			local volume = { id = tags.UUID or tostring(partition_number or 0), label = tags.LABEL or partition_name ~= "" and partition_name or nil, volume_format = tags.TYPE, is_encrypted = tags.TYPE == "crypto_LUKS", is_locked = tags.TYPE == "crypto_LUKS", size_bytes = size_bytes, mount_point = nil, folder = nil, read_space = nil, mount = nil, unmount_and_lock = nil }
			--: is(volume, disks.Volume)
			found_partitions[#found_partitions + 1] = { partition_number = partition_number, partition_fingerprint = ("%s %d %d %s %s"):format(partition_number or "", offset_bytes, size_bytes, tags.UUID or "", tags.TYPE or ""), existing_partition = { volume = volume, offset_bytes = offset_bytes, size_bytes = size_bytes } }
		end
		command_queue.run_read_only(sfdisk_runner, steps, sfdisk.itself.call({ sfdisk.itself.json(image_file.path) }), function(error_result)
			if error_result.discriminator ~= "failed" or not error_result.error_message:find("does not contain a recognized partition table", 1, true) then return on_error(error_result) end
			probe_content(steps, 0, dependencies.image_size_bytes, on_error, function(tags)
				add_partition(nil, 0, dependencies.image_size_bytes, nil, tags)
				continuation({ found_partitions = found_partitions, has_partition_table = false, sector_bytes = 512, is_gpt = true })
			end)
		end, function(output)
			local sfdisk_output = json_schema.fields_from_json((json.parse(output)))
			local partition_table = json_schema.fields_from_json(sfdisk_output and sfdisk_output.partitiontable)
			if not partition_table then return on_error(results.failed("sfdisk told something else than what is there")) end
			local sector_bytes, json_partitions = json_schema.number_from_json(partition_table.sectorsize) or 512, json_schema.items_from_json(partition_table.partitions) or {}
			local index = 0
			local function probe_next_partition()
				--: returns()
				index = index + 1
				local json_partition = json_schema.fields_from_json(json_partitions[index])
				if not json_partition then
					table.sort(found_partitions, function(partition, other_partition) return partition.existing_partition.offset_bytes < other_partition.existing_partition.offset_bytes end)
					return continuation({ found_partitions = found_partitions, has_partition_table = true, sector_bytes = sector_bytes, is_gpt = json_schema.text_from_json(partition_table.label) == "gpt" })
				end
				local offset_bytes, size_bytes, partition_type = (json_schema.number_from_json(json_partition.start) or 0) * sector_bytes, (json_schema.number_from_json(json_partition.size) or 0) * sector_bytes, json_schema.text_from_json(json_partition.type)
				local digits = (json_schema.text_from_json(json_partition.node) or ""):sub(#image_file.path + 1):match("%d+$")
				local partition_number = digits and tonumber(digits)
				-- An extended partition (MBR types 5, f and 85) only contains other partitions.
				if partition_type == "5" or partition_type == "f" or partition_type == "85" then return probe_next_partition() end
				probe_content(steps, offset_bytes, size_bytes, on_error, function(tags)
					add_partition(partition_number, offset_bytes, size_bytes, json_schema.text_from_json(json_partition.name), tags)
					probe_next_partition()
				end)
			end
			probe_next_partition()
		end)
	end
	local function fingerprint_from_content(content)
		--: is(content, PartitionTableContent)
		--: returns(String)
		local parts = { tostring(content.has_partition_table) } --: is(parts, List(String))
		for _, found_partition in ipairs(content.found_partitions) do parts[#parts + 1] = found_partition.partition_fingerprint end
		return table.concat(parts, "\n")
	end

	local function find_problem(planned_partition)
		--: is(planned_partition, partitioning.PlannedPartition)
		--: returns(Optional(String))
		local volume_format, label = planned_partition.volume_format, planned_partition.label
		if volume_format and not dependencies.mkfs_programs_by_format[volume_format] then return "creating " .. volume_format .. " isn't supported" end
		if not label then return nil end
		if label:find('["%c]') then return "a volume can't be called that" end
		local max_bytes = volume_format == "vfat" and MAX_FAT_LABEL_BYTES or volume_format and MAX_EXT_LABEL_BYTES or MAX_PARTITION_NAME_BYTES
		if #label > max_bytes then return ("the name of a volume like this can have at most %d bytes"):format(max_bytes) end
		return nil
	end

	local function create_file_system(steps, planned_partition, content, on_error, continuation)
		--: is(steps, results.OperationSequence)
		--: is(planned_partition, partitioning.PlannedPartition)
		--: is(content, PartitionTableContent)
		--: is(on_error, Function({ results.ErrorResult }, {}))
		--: is(continuation, Function({}, {}))
		--: returns()
		local volume_format, label, size_kib_text = planned_partition.volume_format, planned_partition.label, argument_list.text_from_number(math.floor(planned_partition.size_bytes / 1024))
		local mkfs_program = volume_format and dependencies.mkfs_programs_by_format[volume_format]
		if not volume_format or not mkfs_program then return continuation() end
		local command_call
		if volume_format == "vfat" then
			local mkfs_options = mkfs_fat.itself
			local arguments = { mkfs_options.offset(planned_partition.offset_bytes / content.sector_bytes) }
			if label then arguments[#arguments + 1] = mkfs_options.n(label) end
			arguments[#arguments + 1] = mkfs_options.path(image_file)
			arguments[#arguments + 1] = mkfs_options.text(size_kib_text)
			command_call = mkfs_options.call(arguments)
		else
			local mkfs_options = mke2fs.itself
			local arguments = { mkfs_options.F(), mkfs_options.q(), mkfs_options.t(volume_format), mkfs_options.E("offset=" .. argument_list.text_from_number(planned_partition.offset_bytes)) }
			if label then arguments[#arguments + 1] = mkfs_options.L(label) end
			arguments[#arguments + 1] = mkfs_options.path(image_file)
			arguments[#arguments + 1] = mkfs_options.text(size_kib_text .. "k")
			command_call = mkfs_options.call(arguments)
		end
		command_queue.run(create_runner(mkfs_program), steps, command_call, on_error, function() continuation() end)
	end

	local function apply_partitioning(planned_content, planned_partitioning, callback)
		--: is(planned_content, PartitionTableContent)
		--: is(planned_partitioning, partitioning.Partitioning)
		--: is(callback, results.ResultCallback(results.NoValue))
		--: returns(results.Operation)
		local steps = results.create_operation_sequence()
		read_partition_table(steps, callback, function(current_content)
			if fingerprint_from_content(current_content) ~= fingerprint_from_content(planned_content) then return callback(results.failed("the disk isn't as it was when this was planned")) end
			local progress_message = nil --: is(progress_message, Optional(String))
			local function fail(error_result)
				--: is(error_result, results.ErrorResult)
				--: returns()
				local current_progress_message = progress_message
				if current_progress_message and error_result.discriminator ~= "unclear" then return callback(results.failed(results.error_message_from_result(error_result) .. "; " .. current_progress_message)) end
				callback(error_result)
			end
			local index = 0
			local function create_next_file_system()
				--: returns()
				index = index + 1
				local planned_partition = planned_partitioning.planned_partitions[index]
				if not planned_partition then return callback(results.success_without_value) end
				if planned_partition.kept_partition then return create_next_file_system() end
				create_file_system(steps, planned_partition, current_content, fail, create_next_file_system)
			end
			local partition_types = (planned_partitioning.creates_partition_table or current_content.is_gpt) and PARTITION_TYPES.gpt or PARTITION_TYPES.dos
			local script_lines = {} --: is(script_lines, List(String))
			if planned_partitioning.creates_partition_table then script_lines[1] = "label: gpt" end
			local new_partition_count = 0
			for _, planned_partition in ipairs(planned_partitioning.planned_partitions) do
				if not planned_partition.kept_partition then
					new_partition_count = new_partition_count + 1
					local label = planned_partition.label
					script_lines[#script_lines + 1] = ("start=%d, size=%d, type=%s%s"):format(planned_partition.offset_bytes / current_content.sector_bytes, planned_partition.size_bytes / current_content.sector_bytes, planned_partition.volume_format == "vfat" and partition_types.windows or partition_types.linux,
						label and (planned_partitioning.creates_partition_table or current_content.is_gpt) and (', name="%s"'):format(label) or "")
				end
			end
			local function add_partitions()
				if new_partition_count == 0 and not planned_partitioning.creates_partition_table then return callback(results.success_without_value) end
				local sfdisk_options = sfdisk.itself
				-- Wipes old signatures, which would otherwise be found in the new volumes. With append, sfdisk only wipes the new
				-- partitions.
				local arguments = { sfdisk_options.quiet(), sfdisk_options.wipe_partitions("always"), sfdisk_options.wipe(planned_partitioning.creates_partition_table and "always" or "never") }
				if not planned_partitioning.creates_partition_table then arguments[#arguments + 1] = sfdisk_options.append() end
				arguments[#arguments + 1] = sfdisk_options.path(image_file)
				command_queue.ask(sfdisk_runner, steps, sfdisk_options.call(arguments), { has_side_effects = true, input = table.concat(script_lines, "\n") .. "\n" }, fail, function()
					progress_message = "the volumes are there, but not all have their format"
					create_next_file_system()
				end)
			end
			if planned_partitioning.creates_partition_table or #planned_partitioning.removed_partitions == 0 then return add_partitions() end
			local removed_partition_numbers = {} --: is(removed_partition_numbers, List(String))
			for _, found_partition in ipairs(current_content.found_partitions) do
				for _, removed_partition in ipairs(planned_partitioning.removed_partitions) do if removed_partition.offset_bytes == found_partition.existing_partition.offset_bytes and found_partition.partition_number then removed_partition_numbers[#removed_partition_numbers + 1] = argument_list.text_from_number(found_partition.partition_number) end end
			end
			local sfdisk_options = sfdisk.itself
			local arguments = { sfdisk_options.quiet(), sfdisk_options.raw("--delete"), sfdisk_options.path(image_file) }
			for _, partition_number in ipairs(removed_partition_numbers) do arguments[#arguments + 1] = sfdisk_options.text(partition_number) end
			command_queue.run(sfdisk_runner, steps, sfdisk_options.call(arguments), fail, function()
				progress_message = "what was to go is gone"
				add_partitions()
			end)
		end)
		return steps.operation
	end

	local image_file_disks = { list_disks = function(callback)
		local steps = results.create_operation_sequence()
		read_partition_table(steps, callback, function(content)
			local volumes, existing_partitions = {}, {}
			--: is(volumes, List(disks.Volume)); is(existing_partitions, List(partitioning.ExistingPartition))
			for index, found_partition in ipairs(content.found_partitions) do volumes[index], existing_partitions[index] = found_partition.existing_partition.volume, found_partition.existing_partition end
			local disk = { id = image_file.path, name = dependencies.disk_name, disk_category = "image", size_bytes = dependencies.image_size_bytes, is_removable = false, volumes = volumes, eject = nil, plan_partitioning = function(requested_volumes, plan_callback)
				--: is(plan_callback, results.ResultCallback(change_plans.ChangePlan))
				local calculated_partitioning, error_message = partitioning.calculate_partitioning(dependencies.image_size_bytes, existing_partitions, content.has_partition_table, requested_volumes)
				if not calculated_partitioning then return results.deliver_later(event_loop, plan_callback, results.failed(error_message or "it can't be")) end
				local planned_partitioning = calculated_partitioning
				for _, planned_partition in ipairs(planned_partitioning.planned_partitions) do
					local partition_error_message = not planned_partition.kept_partition and find_problem(planned_partition)
					if partition_error_message then return results.deliver_later(event_loop, plan_callback, results.failed(partition_error_message)) end
				end
				local changes, losses = partitioning.describe_partitioning(planned_partitioning, dependencies.disk_name)
				local change_plan = { changes = changes, irreversible_losses = losses, unknown_effects = {}, download_size_bytes = nil, apply_changes = change_plans.create_single_use_apply(event_loop, function(apply_callback) return apply_partitioning(content, planned_partitioning, apply_callback) end) }
				--: is(change_plan, change_plans.ChangePlan)
				return results.deliver_later(event_loop, plan_callback, results.success(change_plan))
			end }
			--: is(disk, disks.Disk)
			callback(results.success({ disk }))
		end)
		return steps.operation
	end, subscribe_to_disks = nil, attach_image_read_only = nil } --: is(image_file_disks, disks.Disks)
	return image_file_disks
end

return M
