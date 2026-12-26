-- sysctl_settings({ tools, kernel, tee, kernel_place, prefix, places, own_file }) -> the setting.Settings of the kernel: what it goes by now, and what it's to be set to when the computer starts.
--
--   kernel: a settings.knobs Tree of /proc/sys or of a directory in it. kernel_place: the same directory, for tee, the program that writes there: usually it needs the rights of root. prefix: which one, as "net/", or "": it's part of the names
--   places: the directories that systemd-sysctl(8) reads, the one that counts most first: /etc/sysctl.d, /run/sysctl.d, /usr/lib/sysctl.d. Each { name, folder, can_change, read_linked }. read_linked(name):
--     what is in the file that the link of this name leads to, or nil; the folder itself doesn't follow links, and systems such as NixOS have nothing else there
--   own_file: the name of the file in the first of them that is written here, such as "90-made-here.conf". Files that others wrote aren't changed
--
-- The two needn't agree: anybody who may can write to the kernel without a file, and what is in a file is only read at the start. `change` does both, the kernel first, as that refuses what makes no
-- sense; a Place changes only its file. Nothing says what is possible or what the default is: the kernel had it before the first file was read. After `reset` the kernel keeps
-- what it has until the next start.
-- Of files that have the same name only the one in the directory that counts more is read; of all others, those later in the order of their names count more (sysctl.d(5)). A line with "*"
-- counts only where none names the setting itself.
local commands = require("commands.running")
local files = require("files.file")
local folders = require("folders.folder")
local knobs = require("settings.knobs")
local places = require("commands.places")
local results = require("results")
local running = require("repositories.running")
local settings = require("settings.setting")
local tee = require("commands.made.tee").itself

--: Directory = { name = String, folder = folders.Folder, can_change = Boolean, read_linked = Function({ String }, { Optional(String) }) }
--: Options = { tools = results.Tools, kernel = knobs.Tree, tee = commands.Program, kernel_place = places.Place, prefix = String, places = List(Directory), own_file = String }
--: Line = { pattern = String, is_exact = Boolean, content = String }
--: Read = { name = String, file = Optional(files.File), directory = Directory, text = String, lines = List(Line) }

local RESTART = "after the next start of the computer"

-- "net.ipv4.ip_forward" and "net/ipv4/ip_forward" are the same: whichever of "." and "/" comes first separates, and the other one is part of a name (sysctl.d(5)).
local function path_of(name)
	--: is(name, String)
	if name:match("[./]") ~= "." then return name end
	return (name:gsub("[./]", { ["."] = "/", ["/"] = "." }))
end
--: is_function(path_of, { String }, { String })
local function name_of(path)
	--: is(path, String)
	return (path:gsub("[./]", { ["."] = "/", ["/"] = "." }))
end
--: is_function(name_of, { String }, { String })

local function pattern_of(glob)
	--: is(glob, String)
	return "^" .. glob:gsub("[%^%$%(%)%%%.%[%]%+%-]", "%%%0"):gsub("%*", "[^/]*"):gsub("%?", "[^/]") .. "$"
end

local function lines_of(text)
	--: is(text, String)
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
--: is_function(lines_of, { String }, { List(Line) })

local function value_of(text)
	--: is(text, String)
	local number = text:find("^%-?%d+$") and tonumber(text)
	-- Beyond that a Number isn't exact.
	if number and number > -2 ^ 53 and number < 2 ^ 53 then return { is = "number", number = number } end
	return { is = "text", text = text }
end
--: is_function(value_of, { String }, { settings.Value })
local function written(value)
	--: is(value, settings.Value)
	if value.is == "number" then return ("%.17g"):format(value.number)
	elseif value.is == "yes or no" then return value.yes and "1" or "0"
	elseif value.is == "text" then return value.text
	elseif value.is == "texts" then return table.concat(value.texts, " ")
	else return value.written end
end
--: is_function(written, { settings.Value }, { String })
-- Several numbers are separated by a tab when they are read, and by anything when they are written.
local function plain(text)
	--: is(text, String)
	return (text:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

return function(options)
	--: is(options, Options)
	local tools, kernel = options.tools, options.kernel
	local runner = running.new({ tools = tools, program = options.tee, place = options.kernel_place, environment = {}, is_busy = function() return false end })
	-- tee passes on in one piece what it gets in one, and the kernel takes each write as a value of its own.
	local function tell_kernel(steps, below, text, fail, next_)
		--: is(steps, results.Steps)
		--: is(below, String)
		--: is(text, String)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ String, String }, {}))
		running.ask(runner, steps, tee.call({ tee.raw("./" .. below) }), { is_change = true, input = text .. "\n" }, fail, next_)
	end
	--: is_function(tell_kernel, { results.Steps, String, String, Function({ results.Trouble }, {}), Function({ String, String }, {}) }, {})

	-- All files that count, the one that counts most first.
	local function read(steps, fail, next_)
		--: is(steps, results.Steps)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ List(Read) }, {}))
		local found, by_name, at = {}, {}, 0
		--: is(found, List(Read)); is(by_name, Set(String))
		local function next_directory()
			at = at + 1
			local directory = options.places[at]
			if not directory then
				table.sort(found, function(a, b) return a.name > b.name end)
				return next_(found)
			end
			steps.now(results.list_all(directory.folder.list, function(listed)
				--: is(listed, results.Result(List(folders.Entry)))
				if listed.is ~= "done" then return fail(listed) end
				local left = listed.value
				local function next_file()
					local entry = table.remove(left)
					if not entry then return next_directory() end
					if by_name[entry.name] or not entry.name:find("%.conf$") then return next_file() end
					by_name[entry.name] = true
					if entry.is == "link" then
						-- One to /dev/null turns off the file of that name below.
						local text = directory.read_linked(entry.name) or ""
						found[#found + 1] = { name = entry.name, file = nil, directory = directory, text = text, lines = lines_of(text) }
						return next_file()
					elseif entry.is ~= "file" then return next_file() end
					local file = entry
					steps.now(file.file.read(function(result)
						--: is(result, results.Result(String))
						if result.is ~= "done" then return fail(result) end
						found[#found + 1] = { name = file.name, file = file.file, directory = directory, text = result.value, lines = lines_of(result.value) }
						next_file()
					end))
				end
				--: is_function(next_file, {}, {})
				next_file()
			end))
		end
		--: is_function(next_directory, {}, {})
		next_directory()
	end
	--: is_function(read, { results.Steps, Function({ results.Trouble }, {}), Function({ List(Read) }, {}) }, {})

	-- What a file says about it; the last line counts.
	local function said_in(own, path, is_exact)
		--: is(own, Read)
		--: is(path, String)
		--: is(is_exact, Boolean)
		local content = nil
		--: is(content, Optional(String))
		for _, line in ipairs(own.lines) do
			if line.is_exact == is_exact and (is_exact and line.pattern == path or not is_exact and path:find(line.pattern)) then content = line.content end
		end
		return content
	end
	--: is_function(said_in, { Read, String, Boolean }, { Optional(String) })

	-- Our own file, with this line instead of the one before, or without any.
	local function write(steps, files, name, path, content, fail, next_)
		--: is(steps, results.Steps)
		--: is(files, List(Read))
		--: is(name, String)
		--: is(path, String)
		--: is(content, Optional(String))
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({}, {}))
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
		if file and replace then steps.now(replace(text, function(result) if result.is == "done" then next_() else fail(result) end end))
		elseif not file and add_file then steps.now(add_file({ name = options.own_file, content = text }, function(result) if result.is == "done" then next_() else fail(result) end end))
		else fail(results.failed(options.own_file .. " can't be written here")) end
	end
	--: is_function(write, { results.Steps, List(Read), String, String, Optional(String), Function({ results.Trouble }, {}), Function({}, {}) }, {})

	local function setting_of(below)
		--: is(below, String)
		local path = options.prefix .. below
		local name = name_of(path)
		-- Whether another file has something that counts more than what is in ours.
		local function is_overruled(files, with_line)
			--: is(files, List(Read))
			--: is(with_line, Boolean)
			for _, one in ipairs(files) do
				if one.name <= options.own_file then return false end
				if said_in(one, path, true) or not with_line and said_in(one, path, false) then return true end
			end
			return false
		end
		local function change_file(value, told)
			--: is(value, settings.Value)
			--: is(told, results.Told(settings.Changed))
			local steps = results.steps()
			read(steps, told, function(files)
				write(steps, files, name, path, written(value), told, function() told(settings.changed(RESTART, is_overruled(files, true))) end)
			end)
			return steps.running
		end
		--: is_function(change_file, { settings.Value, results.Told(settings.Changed) }, { results.Running })
		local function forget(told)
			--: is(told, results.Told(settings.Changed))
			local steps = results.steps()
			read(steps, told, function(files)
				local is_there = false
				for _, one in ipairs(files) do is_there = is_there or one.directory == options.places[1] and one.name == options.own_file and said_in(one, path, true) ~= nil end
				if not is_there then return told(settings.changed("now", false)) end
				write(steps, files, name, path, nil, told, function() told(settings.changed(RESTART, is_overruled(files, true))) end)
			end)
			return steps.running
		end
		--: is_function(forget, { results.Told(settings.Changed) }, { results.Running })
		return { name = name, about = nil, allowed = { is = "anything" }, follow = nil, reset = forget, find_state = function(told)
			--: is(told, results.Told(settings.State))
			local steps = results.steps()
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
				told(results.done(state))
			end)
			return steps.running
		end, change = function(value, told)
			--: is(value, settings.Value)
			--: is(told, results.Told(settings.Changed))
			local text = written(value)
			if text:find("[\n%z]") then return results.later(tools, told, results.failed("it can only have one line")) end
			local steps = results.steps()
			read(steps, told, function(files)
				if not kernel.can_write(below) then return told(results.failed("the kernel only tells this")) end
				local before = kernel.read(below)
				tell_kernel(steps, below, text, told, function()
					write(steps, files, name, path, text, function(trouble)
						if not before then return told(trouble) end
						-- All or nothing.
						tell_kernel(steps, below, before, function() told({ is = "unclear", why = "the kernel has it, but it couldn't be kept for the next start: " .. results.why(trouble) }) end, function() told(trouble) end)
					end, function() told(settings.changed("now", is_overruled(files, true))) end)
				end)
			end)
			return steps.running
		end }
	end
	--: is_function(setting_of, { String }, { settings.Setting })

	return { list = function(told)
		--: is(told, results.Told(results.Part(settings.Setting)))
		local all = {} --: is(all, List(settings.Setting))
		for i, below in ipairs(kernel.list()) do all[i] = setting_of(below) end
		return results.later(tools, told, results.part(all, nil))
	end }
end
