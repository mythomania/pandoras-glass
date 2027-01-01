-- image_file(options) -> the disks.disk.Disks of one file that has all of a disk in it, as virtual computers use them. That needs no rights but those to the file.
--
--   options: tools; sfdisk and blkid: these programs, as linux.commands opens them; makers: by format, the programs that can make it: mke2fs for "ext2", "ext3" and "ext4", mkfs.fat for "vfat". What
--     isn't in it can't be made; directory: where they run; image: the file, which nobody else may write to meanwhile; name: for people; size_bytes: of it
--
-- What is on its volumes can't be reached: only the kernel or a program for each format could do that, so `open` is nil. A virtual computer that runs with the same file would lose its
-- files, and nothing here can see that.
local blkid = require("commands.made.blkid")
local commands = require("commands.process_runner")
local disks = require("disks.disk")
local division = require("disks.division")
local json = require("web.json")
local mke2fs = require("commands.made.mke2fs")
local mkfs_fat = require("commands.made.mkfs_fat")
local places = require("commands.path_capabilities")
local plans = require("change_plans.change_plan")
local results = require("results")
local running = require("repositories.command_queue")
local schema = require("net.json_schema")
local sfdisk = require("commands.made.sfdisk")
local words = require("commands.argument_list")

--: Options = { tools = results.EventLoop, sfdisk = commands.Program, blkid = commands.Program, makers = Map(String, commands.Program), directory = places.PathCapability, image = places.PathCapability, name = String, size_bytes = Number }
-- number: in the table, nil for a disk that isn't divided
--: Found = { number = Optional(Number), identity = String, part = division.Part }
--: Seen = { found = List(Found), is_divided = Boolean, sector_bytes = Number, is_gpt = Boolean }

-- GUIDs and, for the older table, numbers of partition types: as in disks.udisks.
local TYPES = { gpt = { windows = "EBD0A0A2-B9E5-4433-87C0-68B6B72699C7", linux = "0FC63DAF-8483-4772-8E79-3D69D8477DE4" }, dos = { windows = "c", linux = "83" } }
-- FAT, and a partition in a GPT (36 characters of UTF-16).
local MOST_FAT_LABEL, MOST_EXT_LABEL, MOST_NAME = 11, 16, 36

return function(options)
	--: is(options, Options)
	local tools, image = options.tools, options.image
	local function runner(program)
		--: is(program, commands.Program)
		--: returns(running.Runner)
		return running.new({ event_loop = tools, program = program, working_directory = options.directory, environment = {}, is_busy_message = function(said) return said:find("Device or resource busy", 1, true) ~= nil end })
	end
	local tabler, prober = runner(options.sfdisk), runner(options.blkid)

	-- What is in one part of the file: format, label and id.
	local function probe(steps, offset, size, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(offset, Number)
		--: is(size, Number)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Map(String, String) }, {}))
		--: returns()
		local none = {} --: is(none, Map(String, String))
		running.run_read_only(prober, steps, blkid.itself.call({ blkid.itself.probe(), blkid.itself.output("export"), blkid.itself.offset(words.text_from_number(offset)), blkid.itself.size(words.text_from_number(size)), blkid.itself.path(image) }), function(trouble)
			-- blkid(8), "EXIT STATUS": nothing was found.
			if trouble.discriminator == "failed" and trouble.error_message == options.blkid.name .. " ended with 2" then return next_(none) end
			fail(trouble)
		end, function(output)
			local all = {} --: is(all, Map(String, String))
			for key, value in output:gmatch("([%w_]+)=([^\n]*)") do all[key] = value:gsub("\\(.)", "%1") end
			next_(all)
		end)
	end

	local function see(steps, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Seen }, {}))
		--: returns()
		local found = {} --: is(found, List(Found))
		local function add(number, offset, size, name, about)
			--: is(number, Optional(Number))
			--: is(offset, Number)
			--: is(size, Number)
			--: is(name, Optional(String))
			--: is(about, Map(String, String))
			--: returns()
			local volume = { id = about.UUID or tostring(number or 0), label = about.LABEL or name ~= "" and name or nil, format = about.TYPE, is_encrypted = about.TYPE == "crypto_LUKS", is_locked = about.TYPE == "crypto_LUKS", size_bytes = size, place = nil, folder = nil, find_space = nil, open = nil, close = nil }
			--: is(volume, disks.Volume)
			found[#found + 1] = { number = number, identity = ("%s %d %d %s %s"):format(number or "", offset, size, about.UUID or "", about.TYPE or ""), part = { volume = volume, offset_bytes = offset, size_bytes = size } }
		end
		running.run_read_only(tabler, steps, sfdisk.itself.call({ sfdisk.itself.json(image.path) }), function(trouble)
			if trouble.discriminator ~= "failed" or not trouble.error_message:find("does not contain a recognized partition table", 1, true) then return fail(trouble) end
			probe(steps, 0, options.size_bytes, fail, function(about)
				add(nil, 0, options.size_bytes, nil, about)
				next_({ found = found, is_divided = false, sector_bytes = 512, is_gpt = true })
			end)
		end, function(output)
			local whole = schema.fields_from_json((json.parse(output)))
			local own = schema.fields_from_json(whole and whole.partitiontable)
			if not own then return fail(results.failed("sfdisk told something else than what is there")) end
			local sector, left = schema.number_from_json(own.sectorsize) or 512, schema.items_from_json(own.partitions) or {}
			local at = 0
			local function next_one()
				--: returns()
				at = at + 1
				local one = schema.fields_from_json(left[at])
				if not one then
					table.sort(found, function(a, b) return a.part.offset_bytes < b.part.offset_bytes end)
					return next_({ found = found, is_divided = true, sector_bytes = sector, is_gpt = schema.text_from_json(own.label) == "gpt" })
				end
				local start, size, type_ = (schema.number_from_json(one.start) or 0) * sector, (schema.number_from_json(one.size) or 0) * sector, schema.text_from_json(one.type)
				local digits = (schema.text_from_json(one.node) or ""):sub(#image.path + 1):match("%d+$")
				local number = digits and tonumber(digits)
				-- An extended partition of the older kind only has others in it.
				if type_ == "5" or type_ == "f" or type_ == "85" then return next_one() end
				probe(steps, start, size, fail, function(about)
					add(number, start, size, schema.text_from_json(one.name), about)
					next_one()
				end)
			end
			next_one()
		end)
	end
	local function identity_of(seen)
		--: is(seen, Seen)
		--: returns(String)
		local all = { tostring(seen.is_divided) } --: is(all, List(String))
		for _, one in ipairs(seen.found) do all[#all + 1] = one.identity end
		return table.concat(all, "\n")
	end

	local function problem_of_piece(piece)
		--: is(piece, division.Piece)
		--: returns(Optional(String))
		local format, label = piece.format, piece.label
		if format and not options.makers[format] then return "creating " .. format .. " isn't supported" end
		if not label then return nil end
		if label:find('["%c]') then return "a volume can't be called that" end
		local most = format == "vfat" and MOST_FAT_LABEL or format and MOST_EXT_LABEL or MOST_NAME
		if #label > most then return ("the name of a volume like this can have at most %d bytes"):format(most) end
		return nil
	end

	local function make_format(steps, piece, seen, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(piece, division.Piece)
		--: is(seen, Seen)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		local format, label, blocks = piece.format, piece.label, words.text_from_number(math.floor(piece.size_bytes / 1024))
		local maker = format and options.makers[format]
		if not format or not maker then return next_() end
		local call
		if format == "vfat" then
			local own = mkfs_fat.itself
			local list = { own.offset(piece.offset_bytes / seen.sector_bytes) }
			if label then list[#list + 1] = own.n(label) end
			list[#list + 1] = own.path(image)
			list[#list + 1] = own.text(blocks)
			call = own.call(list)
		else
			local own = mke2fs.itself
			local list = { own.F(), own.q(), own.t(format), own.E("offset=" .. words.text_from_number(piece.offset_bytes)) }
			if label then list[#list + 1] = own.L(label) end
			list[#list + 1] = own.path(image)
			list[#list + 1] = own.text(blocks .. "k")
			call = own.call(list)
		end
		running.run(runner(maker), steps, call, fail, function() next_() end)
	end

	local function carry_out(seen, plan, told)
		--: is(seen, Seen)
		--: is(plan, division.Division)
		--: is(told, results.ResultCallback(results.NoValue))
		--: returns(results.Operation)
		local steps = results.create_operation_sequence()
		see(steps, told, function(now)
			if identity_of(now) ~= identity_of(seen) then return told(results.failed("the disk isn't as it was when this was planned")) end
			local how_far = nil --: is(how_far, Optional(String))
			local function fail(trouble)
				--: is(trouble, results.ErrorResult)
				--: returns()
				local far = how_far
				if far and trouble.discriminator ~= "unclear" then return told(results.failed(results.error_message_from_result(trouble) .. "; " .. far)) end
				told(trouble)
			end
			local at = 0
			local function format_next()
				--: returns()
				at = at + 1
				local piece = plan.pieces[at]
				if not piece then return told(results.success_without_value) end
				if piece.kept then return format_next() end
				make_format(steps, piece, now, fail, format_next)
			end
			local kinds = (plan.makes_table or now.is_gpt) and TYPES.gpt or TYPES.dos
			local lines = {} --: is(lines, List(String))
			if plan.makes_table then lines[1] = "label: gpt" end
			local count = 0
			for _, piece in ipairs(plan.pieces) do
				if not piece.kept then
					count = count + 1
					local label = piece.label
					lines[#lines + 1] = ("start=%d, size=%d, type=%s%s"):format(piece.offset_bytes / now.sector_bytes, piece.size_bytes / now.sector_bytes, piece.format == "vfat" and kinds.windows or kinds.linux,
						label and (plan.makes_table or now.is_gpt) and (', name="%s"'):format(label) or "")
				end
			end
			local function add_all()
				if count == 0 and not plan.makes_table then return told(results.success_without_value) end
				local own = sfdisk.itself
				-- What was there before would still be found in a new volume otherwise. With append, only the new ones are wiped.
				local list = { own.quiet(), own.wipe_partitions("always"), own.wipe(plan.makes_table and "always" or "never") }
				if not plan.makes_table then list[#list + 1] = own.append() end
				list[#list + 1] = own.path(image)
				running.ask(tabler, steps, own.call(list), { has_side_effects = true, input = table.concat(lines, "\n") .. "\n" }, fail, function()
					how_far = "the volumes are there, but not all have their format"
					format_next()
				end)
			end
			if plan.makes_table or #plan.goes == 0 then return add_all() end
			local numbers = {} --: is(numbers, List(String))
			for _, one in ipairs(now.found) do
				for _, part in ipairs(plan.goes) do if part.offset_bytes == one.part.offset_bytes and one.number then numbers[#numbers + 1] = words.text_from_number(one.number) end end
			end
			local own = sfdisk.itself
			local list = { own.quiet(), own.raw("--delete"), own.path(image) }
			for _, one in ipairs(numbers) do list[#list + 1] = own.text(one) end
			running.run(tabler, steps, own.call(list), fail, function()
				how_far = "what was to go is gone"
				add_all()
			end)
		end)
		return steps.operation
	end

	return { list = function(told)
		--: is(told, results.ResultCallback(List(disks.Disk)))
		local steps = results.create_operation_sequence()
		see(steps, told, function(seen)
			local volumes, parts = {}, {}
			--: is(volumes, List(disks.Volume)); is(parts, List(division.Part))
			for i, one in ipairs(seen.found) do volumes[i], parts[i] = one.part.volume, one.part end
			local disk = { id = image.path, name = options.name, kind = "image", size_bytes = options.size_bytes, is_removable = false, volumes = volumes, take_out = nil, plan_division = function(wanted, tell)
				--: is(tell, results.ResultCallback(plans.ChangePlan))
				local own, why = division.calculate_division(options.size_bytes, parts, seen.is_divided, wanted)
				if not own then return results.deliver_later(tools, tell, results.failed(why or "it can't be")) end
				local plan = own
				for _, piece in ipairs(plan.pieces) do
					local problem = not piece.kept and problem_of_piece(piece)
					if problem then return results.deliver_later(tools, tell, results.failed(problem)) end
				end
				local changes, losses = division.plan_parts(plan, options.name)
				local whole = { changes = changes, irreversible_losses = losses, unknown_effects = {}, download_size_bytes = nil, apply_changes = plans.create_single_use_apply(tools, function(done) return carry_out(seen, plan, done) end) }
				--: is(whole, plans.ChangePlan)
				return results.deliver_later(tools, tell, results.success(whole))
			end }
			--: is(disk, disks.Disk)
			told(results.success({ disk }))
		end)
		return steps.operation
	end, follow = nil, add_image = nil }
end
