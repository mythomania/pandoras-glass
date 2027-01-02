-- What asking through the program (docs/asking.md) uses of the computer.
--
--   asking(file_system, memory_allocator, list_asked_folders) -> { blank_picture, read_input, who_of }. list_asked_folders(): where starts can have handed over what they ask for (pdog.open_requests)
--     who_of(process): which program asks, if that process is the start that waits (pdog.startup.action_results' Who): the name of what started it, and where that start works
--     blank_picture(): the content of a PNG file with a white picture to draw on
--     read_input(ticket): what the start with this ticket had on its standard input, or nil; it's taken from where it was handed over
local file_systems = require("files.file_system")
local memories = require("bind.memory")
local asking = require("pdog.external_questions")
local asked = require("pdog.open_requests")

-- The pixels of a new picture.
local WIDE, HIGH = 1280, 720
-- A shell that runs a command line, as `git` starts an editor and an agent starts anything, isn't who asks: what started it is. So many are passed over at most.
local SHELLS, MOST_SHELLS = { sh = true, bash = true, dash = true, zsh = true, fish = true, ksh = true }, 8

return function(file_system, memory_allocator, list_asked_folders)
	--: is(file_system, file_systems.FileSystem); is(memory_allocator, memories.Memory); is(list_asked_folders, Function({}, { List(String) }))
	-- The name of a process and the number of the one that started it, as Linux says them (proc_pid_stat(5), proc_pid_comm(5)); nil if it's gone.
	local function process_at(number)
		local stat, name = file_system.read_file("/proc/" .. number .. "/stat"), file_system.read_file("/proc/" .. number .. "/comm")
		-- The name stands in brackets and can contain any of them, so what comes after the last one counts.
		local parent = stat and tonumber(stat:match("^.*%) %S (%d+)"))
		if not parent or not name then return nil end
		return (name:gsub("\n$", "")), parent
	end
	local function runs_a_line(number)
		local line = file_system.read_file("/proc/" .. number .. "/cmdline") or ""
		for word in line:gmatch("%Z+") do if word:find("^%-%a*c%a*$") then return true end end
		return false
	end
	return { who_of = function(process)
		local directory = file_system.read_link("/proc/" .. process .. "/cwd")
		local _, above = process_at(process)
		local name
		for _ = 1, MOST_SHELLS do
			if not above or above <= 1 then break end
			local number = above
			name, above = process_at(number)
			if not name or not SHELLS[name] or not runs_a_line(number) then break end
		end
		if not name then return nil end
		local who = { name = name, directory = directory } --: is(who, asking.Who)
		return who
	end, blank_picture = function()
		local px = memory_allocator.UInt32s(WIDE * HIGH)
		px:fill(0, WIDE * HIGH, 0xffffffff)
		return require("draw.png_encoder")(memory_allocator).encode_image({ pixels = px, width = WIDE, height = HIGH }, {})
	end, read_input = function(ticket)
		for _, directory in ipairs(list_asked_folders()) do
			local path = asked.input_path(directory, ticket)
			local input = file_system.read_file(path)
			if input then
				file_system.remove_file_or_link(path)
				return input
			end
		end
		return nil
	end }
end
