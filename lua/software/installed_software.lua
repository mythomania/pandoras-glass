-- The installed software of all sources as one list (software.software_rows), in which a program that several sides know is one row.
--
--   listed.listing(options) -> { listing, list_known }. listing: the software_rows Listing; each `list` reads all sources again. list_known(told): as `list`, from what
--     was read last if anything was, for who asks often
--   options: tools. sources: software.software_source's, in the order in which they claim a file. disk: to read .desktop files with
--     entry_folders: the folders of the desktop's menu, the first wins (XDG Base Directory Specification: "applications" in the data folders)
--     icon(name) -> the path of the file of an icon that a desktop entry names, or nil. running() -> the processes that this person can see: key: as the list of
--       running programs has it. name. program: the path of its program file, without links
--     settings_folders: where programs keep their settings in a folder of their name, usually "$XDG_CONFIG_HOME"
--
-- How things are joined:
--   A desktop entry belongs to the package that its file belongs to (source.find_owner of the file's path without links). That is the source's own record.
--   A package of one source whose `program` belongs to a package of another source is that package's launcher: it's no row, and its entry goes to that package.
--   Packages of several sources with the same first folder are one row with several sources, as a store path that a system and a profile both have.
--   A process belongs to the package that its program file belongs to. Guess: if that package was pulled in and exactly one requested package needs it directly,
--     the process also counts as that one's, as a browser that is started by a wrapper package.
--   Settings: what the source says; else, as a guess, a folder in `settings_folders` named as the package or as its desktop entry.
local entries = require("programs.desktop_entry")
local property = require("search.property")
local results = require("results")
local rows = require("software.software_rows")
local sources = require("software.software_source")

local M = {}

--: local Running = results.Operation
--: Process = {
--:   key = String,
--:   name = String,
--:   program = String,
--: }
--: Options = {
--:   event_loop = results.EventLoop,
--:   sources = List(sources.Source),
--:   disk = sources.Disk,
--:   entry_folders = List(String),
--:   icon = Function({ String }, { Optional(String) }),
--:   list_running_processes = Function({}, { List(Process) }),
--:   settings_folders = List(String),
--: }
--: is_data_type(Options)
--: Member = {
--:   source = sources.Source,
--:   package = sources.Package,
--: }
-- One row. ids: the names of its desktop entries' files without ".desktop". shown: how many of them the menu shows
--: Joined = {
--:   key = String,
--:   name = String,
--:   members = List(Member),
--:   ids = List(String),
--:   shown = Number,
--:   icon = Optional(String),
--:   about = Optional(String),
--:   needs = List(Joined),
--:   needed_by = List(Joined),
--:   is_requested = Optional(Boolean),
--:   is_guessed = Boolean,
--: }
--: InstalledSoftwareList = {
--:   listing = rows.Listing,
--:   list_known = Function({ results.ResultCallback(results.ListPage(rows.Row)) }, { Running }),
--: }

-- How many rows are listed at once, as each is written for who asks from afar.
local PART = 128

-- A key is part of an address, so it has letters, digits, "." and "-" as they are, and every other byte as "_" and two digits.
local function key_of(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("[^%w.-]", function(one) return ("_%02x"):format(one:byte() or 0) end))
end
local function text(name, value)
	--: is(name, String); is(value, String)
	--: returns(property.TextProperty)
	local own = { discriminator = "text", name = name, text = value } --: is(own, property.TextProperty)
	return own
end

local function need_of(need)
	--: is(need, Optional(sources.ChangeRequirements))
	--: returns(String)
	if not need then return "no" end
	local words = {} --: is(words, List(String))
	if need.privileges then words[#words + 1] = "privileges" end
	local declaration, restart = need.declaration, need.restart
	if declaration then words[#words + 1] = "declaration=" .. declaration end
	if restart then words[#words + 1] = "restart=" .. restart end
	return table.concat(words, "\t")
end

function M.listing(o)
	--: is(o, Options)
	--: returns(InstalledSoftwareList)
	local tools, disk = o.event_loop, o.disk
	local known = nil --: is(known, Optional(List(Joined)))
	local by_key, by_member = {}, {} --: is(by_key, Map(String, Joined)); is(by_member, Map(String, Joined))
	local known_losses = {} --: is(known_losses, List(results.DataLoss))

	-- The row that a file belongs to, by the first source that claims it.
	local function owner_of(path, but)
		--: is(path, String); is(but, Optional(sources.Source))
		--: returns(Optional(Joined))
		for _, source in ipairs(o.sources) do
			local key = source ~= but and source.find_owner(path) or nil
			local joined = key and by_member[source.id .. "/" .. key]
			if joined then return joined end
		end
		return nil
	end

	local function take_entry(joined, path)
		--: is(joined, Joined); is(path, String)
		--: returns()
		local own = entries.read(disk.read_file(path) or "")
		if own.Type ~= "Application" then return end
		joined.ids[#joined.ids + 1] = (path:match("([^/]+)%.desktop$")) or path
		local icon, title = own.Icon, own.Name
		if not joined.icon and icon then joined.icon = o.icon(icon) end
		joined.about = joined.about or own.Comment or own.GenericName
		if own.NoDisplay == "true" or own.Hidden == "true" or not title then return end
		joined.shown = joined.shown + 1
		joined.name = joined.shown == 1 and title or (joined.members[1] and joined.members[1].package.name or joined.name)
	end

	local function join(lists)
		--: is(lists, List(List(Member)))
		--: returns(List(Joined))
		local all, by_folder = {}, {} --: is(all, List(Joined)); is(by_folder, Map(String, Joined))
		by_key, by_member = {}, {}
		local launchers = {} --: is(launchers, List(Member))
		for _, members in ipairs(lists) do
			for _, member in ipairs(members) do
				if member.package.program then
					launchers[#launchers + 1] = member
					continue
				end
				local folder = member.package.folders[1]
				local known = folder and by_folder[folder]
				local joined = known
				if not joined then
					local new = { key = key_of(member.source.id .. "/" .. member.package.key), name = member.package.name, members = {}, ids = {}, shown = 0, icon = nil, about = member.package.about,
						needs = {}, needed_by = {}, is_requested = nil, is_guessed = false } --: is(new, Joined)
					joined = new
				end
				joined.members[#joined.members + 1] = member
				local is_requested = member.package.is_requested
				if is_requested then
					-- Asked for in one source without a guess counts over a guess in another.
					local guessed = member.package.is_request_guessed == true
					if not joined.is_requested or not guessed then joined.is_guessed = guessed end
				end
				if is_requested ~= nil then joined.is_requested = joined.is_requested or is_requested end
				by_member[member.source.id .. "/" .. member.package.key] = joined
				if not known then
					all[#all + 1], by_key[joined.key] = joined, joined
					if folder then by_folder[folder] = joined end
				end
			end
		end
		-- A program that is only a file is a row unless a package has that file.
		for _, member in ipairs(launchers) do
			local package = member.package
			local program, entry = package.program, package.entry
			local owner = program and owner_of(program, member.source)
			-- A launcher of a program that a package has is that package's own entry, found among the menu's below, or a person's shortcut, which names nothing.
			if owner then continue end
			local joined = { key = key_of(member.source.id .. "/" .. package.key), name = package.name, members = { member }, ids = {}, shown = 0, icon = nil, about = package.about,
				needs = {}, needed_by = {}, is_requested = package.is_requested, is_guessed = package.is_request_guessed == true } --: is(joined, Joined)
			all[#all + 1], by_key[joined.key], by_member[member.source.id .. "/" .. package.key] = joined, joined, joined
			if entry then take_entry(joined, entry) end
		end
		local has = {} --: is(has, Set(String))
		for _, folder in ipairs(o.entry_folders) do
			local names = disk.list(folder) or {}
			table.sort(names)
			for _, name in ipairs(names) do
				if name:sub(-8) ~= ".desktop" or has[name] then continue end
				has[name] = true
				local real = disk.real(folder .. "/" .. name)
				local owner = real and owner_of(real, nil)
				if owner and real then take_entry(owner, real) end
			end
		end
		for _, joined in ipairs(all) do
			local needed = {} --: is(needed, Set(String))
			for _, member in ipairs(joined.members) do
				for _, key in ipairs(member.package.needs) do
					local other = by_member[member.source.id .. "/" .. key]
					if other and other ~= joined and not needed[other.key] then
						needed[other.key] = true
						joined.needs[#joined.needs + 1], other.needed_by[#other.needed_by + 1] = other, joined
					end
				end
			end
		end
		return all
	end

	local function lines_of(all)
		--: is(all, List(Joined))
		--: returns(String)
		local lines = {} --: is(lines, List(String))
		for i, one in ipairs(all) do lines[i] = one.key .. "\t" .. one.name end
		table.sort(lines)
		return table.concat(lines, "\n")
	end

	local function settings_of(joined)
		--: is(joined, Joined)
		--: returns(Optional(String), Boolean)
		local names = {} --: is(names, List(String))
		for _, member in ipairs(joined.members) do
			local settings = member.package.settings
			if settings then return settings, false end
			names[#names + 1] = member.package.name
		end
		for _, id in ipairs(joined.ids) do names[#names + 1], names[#names + 2] = id, id:match("[^.]+$") or id end
		for _, folder in ipairs(o.settings_folders) do
			for _, name in ipairs(names) do
				for _, one in ipairs({ name, name:lower() }) do
					local path = folder .. "/" .. one
					if one ~= "" and not one:find("/", 1, true) and disk.find_file_type(path) == "dir" then return path, true end
				end
			end
		end
		return nil, false
	end

	local function running_of(joined)
		--: is(joined, Joined)
		--: returns(String)
		local lines = {} --: is(lines, List(String))
		for _, process in ipairs(o.list_running_processes()) do
			local owner = owner_of(process.program, nil)
			local is_own = owner == joined
			if owner and not is_own and owner.is_requested ~= true then
				local only, count = nil, 0 --: is(only, Optional(Joined))
				for _, other in ipairs(owner.needed_by) do if other.is_requested then only, count = other, count + 1 end end
				is_own = count == 1 and only == joined
			end
			if is_own then lines[#lines + 1] = process.key .. "\t" .. process.name end
		end
		return table.concat(lines, "\n")
	end

	local function row_of(joined, is_whole)
		--: is(joined, Joined); is(is_whole, Boolean)
		--: returns(rows.Row)
		local all = {} --: is(all, List(property.Property))
		local first = joined.members[1]
		local package = first and first.package
		local size, installed, origin, version = nil, nil, nil, nil
		--: is(size, Optional(Number)); is(installed, Optional(Number)); is(origin, Optional(String)); is(version, Optional(String))
		-- The first source's name last: a column shows the last of several properties of one name.
		for i = #joined.members, 1, -1 do
			local member = joined.members[i]
			if member then all[#all + 1] = text("source", member.source.name) end
		end
		for _, member in ipairs(joined.members) do
			size, installed, origin, version = size or member.package.size_bytes, installed or member.package.installed_unix_seconds, origin or member.package.origin, version or member.package.version
		end
		if package then all[#all + 1] = text("package", package.name) end
		if version then all[#all + 1] = text("version", version) end
		if size then all[#all + 1] = { discriminator = "number", name = "size_bytes", number = size } end
		if installed then all[#all + 1] = { discriminator = "time", name = "installed", unix_seconds = installed } end
		local is_requested, about, icon = joined.is_requested, joined.about, joined.icon
		if is_requested ~= nil then all[#all + 1] = text("installed_as", is_requested and "requested" or "dependency") end
		if is_requested and joined.is_guessed then all[#all + 1] = { discriminator = "yes or no", name = "installed_as_guessed", is_true = true } end
		if about then all[#all + 1] = text("note", about) end
		if origin then all[#all + 1] = text("origin", origin) end
		if icon then all[#all + 1] = text("icon", icon) end
		if is_whole then
			local files = {} --: is(files, List(String))
			local listed = {} --: is(listed, Set(String))
			for _, member in ipairs(joined.members) do
				for _, folder in ipairs(member.package.folders) do
					if not listed[folder] then files[#files + 1], listed[folder] = folder, true end
				end
			end
			if #files > 0 then all[#all + 1] = text("files", table.concat(files, "\n")) end
			local settings, is_guessed = settings_of(joined)
			if settings then
				all[#all + 1] = text("settings", settings)
				if is_guessed then all[#all + 1] = { discriminator = "yes or no", name = "settings_guessed", is_true = true } end
			end
			if #joined.needs > 0 then all[#all + 1] = text("needs", lines_of(joined.needs)) end
			if #joined.needed_by > 0 then all[#all + 1] = text("needed_by", lines_of(joined.needed_by)) end
			local running = running_of(joined)
			if running ~= "" then all[#all + 1] = text("running", running) end
			if first then
				all[#all + 1], all[#all + 2], all[#all + 3] = text("install", need_of(first.source.install)), text("remove", need_of(first.source.remove)), text("update", need_of(first.source.update))
			end
		end
		local row = { key = joined.key, name = joined.name, properties = all } --: is(row, rows.Row)
		return row
	end

	-- Reads all sources, one after the other; done() once what is known is what they have.
	local function read(done)
		--: is(done, Function({}, {}))
		--: returns(Running)
		local steps, lists, losses, at = results.create_operation_sequence(), {}, {}, 0 --: is(lists, List(List(Member))); is(losses, List(results.DataLoss))
		local function next_source()
			--: returns()
			at = at + 1
			local source = o.sources[at]
			if not source then
				known, known_losses = join(lists), losses
				return done()
			end
			steps.set_current_operation(source.list(function(listed)
				if listed.discriminator == "stopped" then return end
				local members = {} --: is(members, List(Member))
				if listed.discriminator == "done" then
					for i, package in ipairs(listed.value.value) do members[i] = { source = source, package = package } end
					for _, loss in ipairs(listed.value.data_losses) do losses[#losses + 1] = loss end
				else losses[#losses + 1] = { lost_item_description = source.name, identifying_content = nil, reason = results.error_message_from_result(listed), changes_missing_since_unix_seconds = nil } end
				lists[#lists + 1] = members
				next_source()
			end))
		end
		next_source()
		return steps.operation
	end

	local function part(all, from)
		--: is(all, List(Joined)); is(from, Number)
		--: returns(results.Success(results.ListPage(rows.Row)))
		local items = {} --: is(items, List(rows.Row))
		for i = from, math.min(#all, from + PART - 1) do
			local one = all[i]
			if one then items[#items + 1] = row_of(one, false) end
		end
		local more = nil --: is(more, Optional(Function({ results.ResultCallback(results.ListPage(rows.Row)) }, { Running })))
		if from + PART <= #all then more = function(hear) return results.deliver_later(tools, hear, part(all, from + PART)) end end
		return results.success_with_list_page(items, more, from == 1 and known_losses or {})
	end

	-- told once; stopping tells "stopped".
	local function after_reading(told, answer)
		--: is(told, results.ResultCallback(T)); is(answer, Function({}, { results.Result(T) }))
		--: returns(Running)
		local is_over = false
		local running = read(function()
			if is_over then return end
			is_over = true
			told(answer())
		end)
		return { cancel = function()
			if is_over then return end
			is_over = true
			running.cancel()
			told({ discriminator = "stopped" })
		end }
	end

	local function list(told)
		--: is(told, results.ResultCallback(results.ListPage(rows.Row)))
		--: returns(Running)
		return after_reading(told, function() return part(known or {}, 1) end)
	end

	local listing = { list = list, find_row_by_key = function(key, told)
		--: is(key, String); is(told, results.ResultCallback(Optional(rows.Row)))
		local function answer()
			--: returns(results.Success(Optional(rows.Row)))
			local one = by_key[key]
			return results.success(one and row_of(one, true) or nil)
		end
		if known then return results.deliver_later(tools, told, answer()) end
		return after_reading(told, answer)
	end, subscribe_to_changes = function(follower)
		--: is(follower, results.EventListener(rows.Changes))
		follower.on_started({ can_have_missed_events = false })
		return { cancel = function() end }
	end } --: is(listing, rows.Listing)
	local own = { listing = listing, list_known = function(told)
		--: is(told, results.ResultCallback(results.ListPage(rows.Row)))
		local all = known
		if all then return results.deliver_later(tools, told, part(all, 1)) end
		return list(told)
	end } --: is(own, InstalledSoftwareList)
	return own
end

return M
