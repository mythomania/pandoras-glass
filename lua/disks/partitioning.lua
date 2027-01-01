-- Calculates new partitions for a disk and describes the changes for a ChangePlan, for all implementations of disks.disk. Doesn't access
-- disks.
local disks = require("disks.disk")
local change_plans = require("change_plans.change_plan")

local M = {}

-- volume: Identifies the partition by comparison with RequestedVolume.kept_volume.
--: ExistingPartition = { volume = disks.Volume, offset_bytes = Number, size_bytes = Number }
-- kept_partition: nil for a new partition.
--: PlannedPartition = { kept_partition = Optional(ExistingPartition), offset_bytes = Number, size_bytes = Number, label = Optional(String), volume_format = Optional(String) }
-- planned_partitions: In the order on the disk.
-- creates_partition_table: Nothing is kept, so the partition table is replaced.
--: Partitioning = { planned_partitions = List(PlannedPartition), removed_partitions = List(ExistingPartition), creates_partition_table = Boolean }

-- Partitions start at multiples of this, as with other partitioning programs. This also leaves enough space for the partition tables at
-- both ends.
local ALIGNMENT_BYTES = 1048576
local MIN_VOLUME_BYTES = ALIGNMENT_BYTES

local function format_size(bytes)
	--: is(bytes, Number)
	--: returns(String)
	local units, index = { "bytes", "kB", "MB", "GB", "TB", "PB" }, 1
	while bytes >= 1000 and index < #units do bytes, index = bytes / 1000, index + 1 end
	local unit = units[index] or ""
	return bytes % 1 == 0 and ("%d %s"):format(bytes, unit) or ("%.1f %s"):format(bytes, unit)
end

local function describe_volume(label, volume_format, size_bytes)
	--: is(label, Optional(String))
	--: is(volume_format, Optional(String))
	--: is(size_bytes, Number)
	--: returns(String)
	return ("%s, %s, %s"):format(label or "without a name", volume_format or "without a format", format_size(size_bytes))
end

-- calculate_partitioning(disk_size_bytes, existing_partitions, has_partition_table, requested_volumes): Returns the partitions that result
--   from requested_volumes, or nil and an error message.
-- existing_partitions: In the order on the disk. Without a partition table, the only one is the whole disk.
function M.calculate_partitioning(disk_size_bytes, existing_partitions, has_partition_table, requested_volumes)
	--: is(disk_size_bytes, Number)
	--: is(existing_partitions, List(ExistingPartition))
	--: is(has_partition_table, Boolean)
	--: is(requested_volumes, List(disks.RequestedVolume))
	--: returns(Optional(Partitioning), Optional(String))
	local end_offset_bytes, planned_partitions, removed_partitions, is_kept_by_index = math.floor(disk_size_bytes / ALIGNMENT_BYTES) * ALIGNMENT_BYTES - ALIGNMENT_BYTES, {}, {}, {}
	--: is(planned_partitions, List(PlannedPartition)); is(removed_partitions, List(ExistingPartition)); is(is_kept_by_index, Map(Number, Boolean))
	local kept_partitions_by_request, last_kept_index = {}, 0 --: is(kept_partitions_by_request, Map(Number, ExistingPartition))
	for i, requested_volume in ipairs(requested_volumes) do
		local volume, requested_bytes = requested_volume.kept_volume, requested_volume.size_bytes
		if volume then
			if not has_partition_table then return nil, "the disk isn't divided, so nothing on it can stay when it is" end
			local kept_index
			for partition_index, partition in ipairs(existing_partitions) do if partition.volume == volume then kept_index = partition_index end end
			if not kept_index then return nil, "a volume that is to stay isn't on this disk" end
			if kept_index <= last_kept_index then return nil, "the volumes that stay have to be in the order in which they are" end
			last_kept_index, kept_partitions_by_request[i], is_kept_by_index[kept_index] = kept_index, existing_partitions[kept_index], true
		elseif requested_bytes and requested_bytes < MIN_VOLUME_BYTES then return nil, "a volume has to have at least " .. format_size(MIN_VOLUME_BYTES) end
	end
	for partition_index, partition in ipairs(existing_partitions) do if not is_kept_by_index[partition_index] then removed_partitions[#removed_partitions + 1] = partition end end
	-- Places the new partitions in the gaps between the kept ones.
	local offset_bytes, request_index = ALIGNMENT_BYTES, 1
	while request_index <= #requested_volumes do
		local kept_partition = kept_partitions_by_request[request_index]
		if kept_partition then
			planned_partitions[#planned_partitions + 1] = { kept_partition = kept_partition, offset_bytes = kept_partition.offset_bytes, size_bytes = kept_partition.size_bytes, label = kept_partition.volume.label, volume_format = kept_partition.volume.volume_format }
			offset_bytes, request_index = math.ceil((kept_partition.offset_bytes + kept_partition.size_bytes) / ALIGNMENT_BYTES) * ALIGNMENT_BYTES, request_index + 1
		else
			local first_request_index, gap_end_bytes, requested_total_bytes, remainder_request_index = request_index, end_offset_bytes, 0, nil
			--: is(remainder_request_index, Optional(Number))
			while request_index <= #requested_volumes and not kept_partitions_by_request[request_index] do
				local requested_volume = requested_volumes[request_index]
				local requested_bytes = requested_volume and requested_volume.size_bytes
				if requested_bytes then requested_total_bytes = requested_total_bytes + math.ceil(requested_bytes / ALIGNMENT_BYTES) * ALIGNMENT_BYTES
				else
					if remainder_request_index then return nil, "only one volume can take all that is left" end
					remainder_request_index = request_index
				end
				request_index = request_index + 1
			end
			local next_kept_partition = kept_partitions_by_request[request_index]
			if next_kept_partition then gap_end_bytes = math.floor(next_kept_partition.offset_bytes / ALIGNMENT_BYTES) * ALIGNMENT_BYTES end
			local remaining_bytes = gap_end_bytes - offset_bytes - requested_total_bytes
			if remaining_bytes < (remainder_request_index and MIN_VOLUME_BYTES or 0) then return nil, ("it doesn't fit: %s are missing"):format(format_size((remainder_request_index and MIN_VOLUME_BYTES or 0) - remaining_bytes)) end
			for new_index = first_request_index, request_index - 1 do
				local requested_volume = requested_volumes[new_index]
				local requested_bytes = requested_volume and requested_volume.size_bytes
				local partition_size_bytes = requested_bytes and math.ceil(requested_bytes / ALIGNMENT_BYTES) * ALIGNMENT_BYTES or remaining_bytes
				planned_partitions[#planned_partitions + 1] = { kept_partition = nil, offset_bytes = offset_bytes, size_bytes = partition_size_bytes, label = requested_volume and requested_volume.label, volume_format = requested_volume and requested_volume.volume_format }
				offset_bytes = offset_bytes + partition_size_bytes
			end
		end
	end
	return { planned_partitions = planned_partitions, removed_partitions = removed_partitions, creates_partition_table = last_kept_index == 0 }
end

-- describe_partitioning(partitioning, disk_name): Returns the changes and losses for a ChangePlan. disk_name: For the user.
function M.describe_partitioning(partitioning, disk_name)
	--: is(partitioning, Partitioning)
	--: is(disk_name, String)
	--: returns(List(change_plans.PlannedChange), List(change_plans.IrreversibleLoss))
	local changes, losses = {}, {}
	--: is(changes, List(change_plans.PlannedChange)); is(losses, List(change_plans.IrreversibleLoss))
	for _, partition in ipairs(partitioning.removed_partitions) do
		local volume_description = describe_volume(partition.volume.label, partition.volume.volume_format, partition.size_bytes)
		changes[#changes + 1] = { discriminator = "removes", label = "a volume of " .. disk_name, previous_value = volume_description, new_value = nil, requires_restart = false }
		-- A loss even if volume_format is nil, which can mean that the format is unknown.
		losses[#losses + 1] = { lost_item_description = "everything on " .. volume_description, reason = "the volume goes" }
	end
	for _, planned_partition in ipairs(partitioning.planned_partitions) do
		if not planned_partition.kept_partition then changes[#changes + 1] = { discriminator = "adds", label = "a volume of " .. disk_name, previous_value = nil, new_value = describe_volume(planned_partition.label, planned_partition.volume_format, planned_partition.size_bytes), requires_restart = false } end
	end
	return changes, losses
end

return M
