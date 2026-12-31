-- What would become of a disk if it was divided anew, for all impls of disks.disk. It only calculates.
--
--   division.of(size_bytes, parts, is_divided, wanted) -> a Division, or nil and why it can't be. parts: what is there now, in its order. is_divided: whether there is a partition table; without one,
--     a part is all of the disk
--   Part: volume: what it's called for whoever wants to keep it. offset_bytes, size_bytes
--   Division: pieces: what is to be there, in its order: kept: the part that stays as it is, or nil for a new one. goes: the parts that don't stay. makes_table: whether the partition table is
--     made anew, as nothing stays
--   division.plan_parts(division, name) -> the changes and the losses for a change_plans.change_plan.Plan. name: that of the disk, for people
local disks = require("disks.disk")
local plans = require("change_plans.change_plan")

local M = {}

--: Part = { volume = disks.Volume, offset_bytes = Number, size_bytes = Number }
--: Piece = { kept = Optional(Part), offset_bytes = Number, size_bytes = Number, label = Optional(String), format = Optional(String) }
--: Division = { pieces = List(Piece), goes = List(Part), makes_table = Boolean }

-- Where partitions begin, as all programs do it: a multiple of this. The tables at both ends have room in as much.
local UNIT = 1048576
local LEAST = UNIT

function M.size_text(bytes)
	--: is(bytes, Number)
	--: returns(String)
	local units, at = { "bytes", "kB", "MB", "GB", "TB", "PB" }, 1
	while bytes >= 1000 and at < #units do bytes, at = bytes / 1000, at + 1 end
	local unit = units[at] or ""
	return bytes % 1 == 0 and ("%d %s"):format(bytes, unit) or ("%.1f %s"):format(bytes, unit)
end

local function describe(label, format, size_bytes)
	--: is(label, Optional(String))
	--: is(format, Optional(String))
	--: is(size_bytes, Number)
	--: returns(String)
	return ("%s, %s, %s"):format(label or "without a name", format or "without a format", M.size_text(size_bytes))
end

function M.calculate_division(size_bytes, parts, is_divided, wanted)
	--: is(size_bytes, Number)
	--: is(parts, List(Part))
	--: is(is_divided, Boolean)
	--: is(wanted, List(disks.Wanted))
	--: returns(Optional(Division), Optional(String))
	local last_place, pieces, goes, stays = math.floor(size_bytes / UNIT) * UNIT - UNIT, {}, {}, {}
	--: is(pieces, List(Piece)); is(goes, List(Part)); is(stays, Map(Number, Boolean))
	-- For each wanted one the part that it keeps, if any.
	local kept, at = {}, 0 --: is(kept, Map(Number, Part))
	for i, one in ipairs(wanted) do
		local volume, size = one.keeps, one.size_bytes
		if volume then
			if not is_divided then return nil, "the disk isn't divided, so nothing on it can stay when it is" end
			local found
			for n, part in ipairs(parts) do if part.volume == volume then found = n end end
			if not found then return nil, "a volume that is to stay isn't on this disk" end
			if found <= at then return nil, "the volumes that stay have to be in the order in which they are" end
			at, kept[i], stays[found] = found, parts[found], true
		elseif size and size < LEAST then return nil, "a volume has to have at least " .. M.size_text(LEAST) end
	end
	for n, part in ipairs(parts) do if not stays[n] then goes[#goes + 1] = part end end
	-- What isn't kept is laid out between those that are.
	local place, i = UNIT, 1
	while i <= #wanted do
		local own = kept[i]
		if own then
			pieces[#pieces + 1] = { kept = own, offset_bytes = own.offset_bytes, size_bytes = own.size_bytes, label = own.volume.label, format = own.volume.format }
			place, i = math.ceil((own.offset_bytes + own.size_bytes) / UNIT) * UNIT, i + 1
		else
			local first, stop, sum, rest = i, last_place, 0, nil
			--: is(rest, Optional(Number))
			while i <= #wanted and not kept[i] do
				local one = wanted[i]
				local size = one and one.size_bytes
				if size then sum = sum + math.ceil(size / UNIT) * UNIT
				else
					if rest then return nil, "only one volume can take all that is left" end
					rest = i
				end
				i = i + 1
			end
			local following = kept[i]
			if following then stop = math.floor(following.offset_bytes / UNIT) * UNIT end
			local left = stop - place - sum
			if left < (rest and LEAST or 0) then return nil, ("it doesn't fit: %s are missing"):format(M.size_text((rest and LEAST or 0) - left)) end
			for n = first, i - 1 do
				local one = wanted[n]
				local size = one and one.size_bytes
				local own_size = size and math.ceil(size / UNIT) * UNIT or left
				pieces[#pieces + 1] = { kept = nil, offset_bytes = place, size_bytes = own_size, label = one and one.label, format = one and one.format }
				place = place + own_size
			end
		end
	end
	return { pieces = pieces, goes = goes, makes_table = at == 0 }
end

function M.plan_parts(division, name)
	--: is(division, Division)
	--: is(name, String)
	--: returns(List(plans.PlannedChange), List(plans.IrreversibleLoss))
	local changes, losses = {}, {}
	--: is(changes, List(plans.PlannedChange)); is(losses, List(plans.IrreversibleLoss))
	for _, part in ipairs(division.goes) do
		local text = describe(part.volume.label, part.volume.format, part.size_bytes)
		changes[#changes + 1] = { discriminator = "removes", label = "a volume of " .. name, previous_value = text, new_value = nil, requires_restart = false }
		-- Also without a format: that means that nobody knows it as well as that there is none (disks.disk).
		losses[#losses + 1] = { lost_item_description = "everything on " .. text, reason = "the volume goes" }
	end
	for _, piece in ipairs(division.pieces) do
		if not piece.kept then changes[#changes + 1] = { discriminator = "adds", label = "a volume of " .. name, previous_value = nil, new_value = describe(piece.label, piece.format, piece.size_bytes), requires_restart = false } end
	end
	return changes, losses
end

return M
