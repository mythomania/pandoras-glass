-- sysctl_settings({ tools, kernel, tee, kernel_place, prefix, places, own_file }) -> the setting.Settings of the kernel: what it goes by now, and what it's to be set to when the computer starts.
--
--   kernel: a settings.sysfs_values Tree of /proc/sys or of a directory in it. kernel_place: the same directory, for tee, the program that writes there: usually it needs the rights of root. prefix: which one, as "net/", or "": it's part of the names
--   places: the directories that systemd-sysctl(8) reads, the one that counts most first: /etc/sysctl.d, /run/sysctl.d, /usr/lib/sysctl.d. Each { name, folder, can_change, read_linked }. read_linked(name):
--     what is in the file that the link of this name leads to, or nil; the folder itself doesn't follow links, and systems such as NixOS have nothing else there
--   own_file: the name of the file in the first of them that is written here, such as "90-made-here.conf". Files that others wrote aren't changed
--
-- The two needn't agree: anybody who may can write to the kernel without a file, and what is in a file is only read at the start. `change` does both, the kernel first, as that refuses what makes no
-- sense; a Place changes only its file. Nothing says what is possible or what the default is: the kernel had it before the first file was read. After `reset` the kernel keeps
-- what it has until the next start.
-- Of files that have the same name only the one in the directory that counts more is read; of all others, those later in the order of their names count more (sysctl.d(5)). A line with "*"
-- counts only where none names the setting itself.
local commands = require("commands.process_runner")
local files = require("files.file")
local folders = require("folders.folder")
local knobs = require("settings.sysfs_values")
local places = require("commands.path_capabilities")
local results = require("results")
local running = require("repositories.command_queue")
local settings = require("settings.setting")
local tee = require("commands.made.tee").itself

--: Directory = { name = String, folder = folders.Folder, can_change = Boolean, read_linked = Function({ String }, { Optional(String) }) }
--: Options = { tools = results.EventLoop, kernel = knobs.Tree, tee = commands.Program, kernel_place = places.PathCapability, prefix = String, places = List(Directory), own_file = String }
--: Line = { pattern = String, is_exact = Boolean, content = String }
--: Read = { name = String, file = Optional(files.File), directory = Directory, text = String, lines = List(Line) }

local RESTART = "after the next start of the computer"

-- "net.ipv4.ip_forward" and "net/ipv4/ip_forward" are the same: whichever of "." and "/" comes first separates, and the other one is part of a name (sysctl.d(5)).
local function path_of(name)
	--: is(name, String)
	--: returns(String)
	if name:match("[./]") ~= "." then return name end
	return (name:gsub("[./]", { ["."] = "/", ["/"] = "." }))
end
local function name_of(path)
	--: is(path, String)
	--: returns(String)
	return (path:gsub("[./]", { ["."] = "/", ["/"] = "." }))
end

local function pattern_of(glob)
	--: is(glob, String)
	--: returns(String)
	return "^" .. glob:gsub("[%^%$%(%)%%%.%[%]%+%-]", "%%%0"):gsub("%*", "[^/]*"):gsub("%?", "[^/]") .. "$"
end

local function lines_of(text)
	--: is(text, String)
	--: returns(List(Line))
	local all = {} --: is(all, List(Line))
	for line in text:gmatch("[^\n]+") do
		local name, content = line:match("^%s*([^=#;%s][^=]-)%s*=%s*(.-)%s*$")
		if name and content then
			-- "-" before it: it may fail.
			local path = path_of((name:gsub("^%-", "")))
			local is_exact = not path:find("[*?]")
			all[#all + 1] = { pattern = is_exact and path or pattern_of(path), is_exact = is_exact, content = content }
		end
	end
	return all
end

local function value_of(text)
	--: is(text, String)
	--: returns(settings.Value)
	local number = text:find("^%-?%d+$") and tonumber(text)
	-- Beyond that a Number isn't exact.
	if number and number > -2 ^ 53 and number < 2 ^ 53 then return { discriminator = "number", number = number } end
	return { discriminator = "text", text = text }
end
local function written(value)
	--: is(value, settings.Value)
	--: returns(String)
	if value.discriminator == "number" then return ("%.17g"):format(value.number)
	elseif value.discriminator == "yes or no" then return value.yes and "1" or "0"
	elseif value.discriminator == "text" then return value.text
	elseif value.discriminator == "texts" then return table.concat(value.texts, " ")
	else return value.written end
end
-- Several numbers are separated by a tab when they are read, and by anything when they are written.
local function plain(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

return function(options)
	--: is(options, Options)
	local tools, kernel = options.tools, options.kernel
	local runner = running.new({ event_loop = tools, program = options.tee, working_directory = options.kernel_place, environment = {}, is_busy_message = function() return false end })
	-- tee passes on in one piece what it gets in one, and the kernel takes each write as a value of its own.
	local function tell_kernel(steps, below, text, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(below, String)
		--: is(text, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ String, String }, {}))
		--: returns()
		running.ask(runner, steps, tee.call({ tee.raw("./" .. below) }), { has_side_effects = true, input = text .. "\n" }, fail, next_)
	end

	-- All files that count, the one that counts most first.
	local function read(steps, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(Read) }, {}))
		--: returns()
		local found, by_name, at = {}, {}, 0
		--: is(found, List(Read)); is(by_name, Set(String))
		local function next_directory()
			--: returns()
			at = at + 1
			local directory = options.places[at]
			if not directory then
				table.sort(found, function(a, b) return a.name > b.name end)
				return next_(found)
			end
			steps.set_current_operation(results.list_all_ignoring_data_losses(directory.folder.list, function(listed)
				--: is(listed, results.Result(List(folders.Entry)))
				if listed.discriminator ~= "done" then return fail(listed) end
				local left = listed.value
				local function next_file()
					--: returns()
					local entry = table.remove(left)
					if not entry then return next_directory() end
					if by_name[entry.name] or not entry.name:find("%.conf$") then return next_file() end
					by_name[entry.name] = true
					if entry.discriminator == "link" then
						-- One to /dev/null turns off the file of that name below.
						local text = directory.read_linked(entry.name) or ""
						found[#found + 1] = { name = entry.name, file = nil, directory = directory, text = text, lines = lines_of(text) }
						return next_file()
					elseif entry.discriminator ~= "file" then return next_file() end
					local file = entry
					steps.set_current_operation(file.file.read(function(result)
						--: is(result, results.Result(String))
						if result.discriminator ~= "done" then return fail(result) end
						found[#found + 1] = { name = file.name, file = file.file, directory = directory, text = result.value, lines = lines_of(result.value) }
						next_file()
					end))
				end
				next_file()
			end))
		end
		next_directory()
	end

	-- What a file says about it; the last line counts.
	local function said_in(own, path, is_exact)
		--: is(own, Read)
		--: is(path, String)
		--: is(is_exact, Boolean)
		--: returns(Optional(String))
		local content = nil
		--: is(content, Optional(String))
		for _, line in ipairs(own.lines) do
			if line.is_exact == is_exact and (is_exact and line.pattern == path or not is_exact and path:find(line.pattern)) then content = line.content end
		end
		return content
	end

	-- Our own file, with this line instead of the one before, or without any.
	local function write(steps, files, name, path, content, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(files, List(Read))
		--: is(name, String)
		--: is(path, String)
		--: is(content, Optional(String))
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		local directory, own = options.places[1], nil
		--: is(own, Optional(Read))
		if not directory or not directory.can_change then return fail(results.failed("this can't be kept for the next start")) end
		for _, one in ipairs(files) do if one.directory == directory and one.name == options.own_file then own = one end end
		local kept = {} --: is(kept, List(String))
		for line in (own and own.text or ""):gmatch("[^\n]+") do
			local parsed = lines_of(line)[1]
			if not parsed or not parsed.is_exact or parsed.pattern ~= path then kept[#kept + 1] = line end
		end
		if content then kept[#kept + 1] = name .. " = " .. content end
		local text = #kept > 0 and table.concat(kept, "\n") .. "\n" or ""
		local file = own and own.file
		if own and not file then return fail(results.failed(options.own_file .. " is a link: something else looks after it")) end
		local replace, add_file = file and file.replace, directory.folder.add_file
		if file and replace then steps.set_current_operation(replace(text, function(result) if result.discriminator == "done" then next_() else fail(result) end end))
		elseif not file and add_file then steps.set_current_operation(add_file({ name = options.own_file, content = text }, function(result) if result.discriminator == "done" then next_() else fail(result) end end))
		else fail(results.failed(options.own_file .. " can't be written here")) end
	end

	local function setting_of(below)
		--: is(below, String)
		--: returns(settings.Setting)
		local path = options.prefix .. below
		local name = name_of(path)
		-- Whether another file has something that counts more than what is in ours.
		local function is_overruled(files, with_line)
			--: is(files, List(Read))
			--: is(with_line, Boolean)
			--: returns(Boolean)
			for _, one in ipairs(files) do
				if one.name <= options.own_file then return false end
				if said_in(one, path, true) or not with_line and said_in(one, path, false) then return true end
			end
			return false
		end
		local function change_file(value, told)
			--: is(value, settings.Value)
			--: is(told, results.ResultCallback(settings.Changed))
			--: returns(results.Operation)
			local steps = results.create_operation_sequence()
			read(steps, told, function(files)
				write(steps, files, name, path, written(value), told, function() told(settings.create_change_result(RESTART, is_overruled(files, true))) end)
			end)
			return steps.operation
		end
		local function forget(told)
			--: is(told, results.ResultCallback(settings.Changed))
			--: returns(results.Operation)
			local steps = results.create_operation_sequence()
			read(steps, told, function(files)
				local is_there = false
				for _, one in ipairs(files) do is_there = is_there or one.directory == options.places[1] and one.name == options.own_file and said_in(one, path, true) ~= nil end
				if not is_there then return told(settings.create_change_result("now", false)) end
				write(steps, files, name, path, nil, told, function() told(settings.create_change_result(RESTART, is_overruled(files, true))) end)
			end)
			return steps.operation
		end
		return { name = name, about = nil, allowed = { discriminator = "anything" }, follow = nil, reset = forget, find_state = function(told)
			--: is(told, results.ResultCallback(settings.State))
			local steps = results.create_operation_sequence()
			read(steps, told, function(files)
				local now, why = kernel.read(below)
				-- Some can only be written to.
				if not now and not kernel.can_write(below) then return told(results.failed(why or "it can't be read")) end
				local own, first = {}, nil
				--: is(own, List(settings.Place)); is(first, Optional(settings.Place))
				for _, is_exact in ipairs({ true, false }) do
					for _, one in ipairs(files) do
						local content = said_in(one, path, is_exact)
						local is_ours = one.directory == options.places[1] and one.name == options.own_file and one.directory.can_change
						if content then
							local place = { name = one.directory.name .. ": " .. one.name, value = value_of(content), change = is_ours and change_file or nil, forget = is_ours and is_exact and forget or nil } --: is(place, settings.Place)
							own[#own + 1] = place
							first = first or place
						end
					end
				end
				local waits = first and first.value and now and plain(written(first.value)) ~= plain(now)
				local state = { in_effect = now and value_of(now) or nil, default = nil, places = own, comes_from = not waits and first or nil, waits_for = waits and RESTART or nil } --: is(state, settings.State)
				told(results.success(state))
			end)
			return steps.operation
		end, change = function(value, told)
			--: is(value, settings.Value)
			--: is(told, results.ResultCallback(settings.Changed))
			local text = written(value)
			if text:find("[\n%z]") then return results.deliver_later(tools, told, results.failed("it can only have one line")) end
			local steps = results.create_operation_sequence()
			read(steps, told, function(files)
				if not kernel.can_write(below) then return told(results.failed("the kernel only tells this")) end
				local before = kernel.read(below)
				tell_kernel(steps, below, text, told, function()
					write(steps, files, name, path, text, function(trouble)
						if not before then return told(trouble) end
						-- All or nothing.
						tell_kernel(steps, below, before, function() told({ discriminator = "unclear", error_message = "the kernel has it, but it couldn't be kept for the next start: " .. results.error_message_from_result(trouble) }) end, function() told(trouble) end)
					end, function() told(settings.create_change_result("now", is_overruled(files, true))) end)
				end)
			end)
			return steps.operation
		end }
	end

	return { list = function(told)
		--: is(told, results.ResultCallback(results.ListPage(settings.Setting)))
		local all = {} --: is(all, List(settings.Setting))
		for i, below in ipairs(kernel.list()) do all[i] = setting_of(below) end
		return results.deliver_later(tools, told, results.success_with_list_page(all, nil))
	end }
end
