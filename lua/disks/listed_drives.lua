-- listed_drives({ tools, disks, again_ms, said }) -> { listing, mount_image, watch_new }: the volumes of a disks.disk.Disks as rows (disks.drive_rows).
--   disks: whichever has them: UDisks on Linux (disks.udisks). again_ms: how long between two looks at the free space, while somebody follows
--   said(text): something that a person should hear after an action that succeeded, such as that a drive can be removed now
--   listing: the disks.drive_rows Listing
--   mount_image(path, told): shows the disk image file there as a disk and mounts the first volume that can be; done with the path of its folder. If it has none, the
--     disk is taken out again
--   watch_new(heard) -> stop: heard(key, name) for each removable or optical volume that comes after the first look, for whoever tells the person of it
--
-- The disks are followed only while somebody follows the listing or watches for new ones, and the free space is looked at again only while somebody follows the listing: who
-- only watches hears what the disks tell by themselves. Watching begins once the disks could be listed, so a computer without them isn't asked again and again.
-- A row is told again when what it says or what can be done with it is different.
local disks = require("disks.disk")
local property = require("finding.property")
local results = require("results")
local rows = require("disks.drive_rows")

--: local Nothing = results.Nothing
--: Options = {
--:   tools = results.Tools,
--:   disks = disks.Disks,
--:   again_ms = Number,
--:   said = Function({ String }, {}),
--: }
-- written: the same text while the row says the same and the same can be done with it. is_told: a person would want to hear that it came
--: Known = {
--:   row = rows.Row,
--:   written = String,
--:   is_told = Boolean,
--: }
--: Made = {
--:   listing = rows.Listing,
--:   mount_image = Optional(Function({ String, results.Told(String) }, { results.Running })),
--:   watch_new = Function({ Function({ String, String }, {}) }, { Function({}, {}) }),
--: }

local KINDS = { internal = "internal", removable = "removable", optical = "optical", image = "disk image" } --: is(KINDS, Map(disks.Kind, String))
-- Whose arrival a person is told: what they just plugged in or put in, not what they mounted themselves.
local TOLD = { removable = true, optical = true } --: is(TOLD, Set(String))

-- A key is part of an address, so it has letters, digits, "." and "-" as they are, and every other byte as "_" and two digits.
local function key_of(id)
	--: is(id, String)
	return (id:gsub("[^%w.-]", function(one) return ("_%02x"):format(one:byte() or 0) end))
end
--: is_function(key_of, { String }, { String })

local function text(name, value)
	--: is(name, String); is(value, String)
	local own = { is = "text", name = name, text = value } --: is(own, property.Text)
	return own
end
--: is_function(text, { String, String }, { property.Text })
local function number(name, value)
	--: is(name, String); is(value, Number)
	local own = { is = "number", name = name, number = value } --: is(own, property.OwnNumber)
	return own
end
--: is_function(number, { String, Number }, { property.OwnNumber })

-- Sizes as a label has them, where a volume has no name: "8.4 MB volume", and "5.0 GB encrypted volume" for one whose name is only known once it's unlocked.
local function size_text(bytes)
	--: is(bytes, Number)
	local units, at = { "bytes", "kB", "MB", "GB", "TB", "PB" }, 1 --: is(units, List(String))
	while bytes >= 1000 and at < #units do bytes, at = bytes / 1000, at + 1 end
	local unit = units[at] or ""
	if at == 1 then return ("%d %s"):format(bytes, unit) end
	if bytes >= 100 then return ("%.0f %s"):format(bytes, unit) end
	return ("%.1f %s"):format(bytes, unit)
end
--: is_function(size_text, { Number }, { String })

-- What UDisks or the kernel says, without the names of D-Bus errors before it and the period after it.
local function reason(trouble)
	--: is(trouble, results.Trouble)
	local why = results.why(trouble):gsub("^GDBus%.Error:[%w_.]+: ", "")
	return (why:gsub("%.+$", ""))
end
--: is_function(reason, { results.Trouble }, { String })

return function(options)
	--: is(options, Options)
	local tools, all = options.tools, options.disks
	local known, is_listed = {}, false --: is(known, Map(String, Known))
	local followers = {} --: is(followers, List(results.Follower(rows.Changes)))
	local watchers = {} --: is(watchers, List(Function({ String, String }, {})))
	local stop_following = nil --: is(stop_following, Optional(Function({}, {})))
	local look_again = function() end

	-- What is refused is said as the app says it: what was tried on what, then the reason.
	local function say(verb, name, act, after)
		--: is(verb, String); is(name, String); is(act, Function({ results.Told(Nothing) }, { results.Running })); is(after, Optional(Function({}, {})))
		return function(told)
			--: is(told, results.Told(Nothing))
			return act(function(result)
				if result.is == "failed" or result.is == "not now" then return told(results.failed("Can't " .. verb .. " “" .. name .. "”: " .. reason(result) .. ".")) end
				if result.is ~= "done" then return told(result) end
				if after then after() end
				look_again()
				told(result)
			end)
		end
	end
	--: is_function(say, { String, String, Function({ results.Told(Nothing) }, { results.Running }), Optional(Function({}, {})) }, { Function({ results.Told(Nothing) }, { results.Running }) })

	-- Opens a volume that needs no password, or with this one -> the path of its folder.
	local function open_volume(volume, name, passphrase, told)
		--: is(volume, disks.Volume); is(name, String); is(passphrase, Optional(String)); is(told, results.Told(String))
		local open = volume.open
		if not open then return results.later(tools, told, results.failed("Can't open “" .. name .. "”: it has no file system that can be mounted.")) end
		local steps = results.steps()
		local function hear(result)
			--: is(result, results.Result(disks.Opened))
			if result.is ~= "done" then
				if result.is == "failed" or result.is == "not now" then return told(results.failed("Can't mount “" .. name .. "”: " .. reason(result) .. ".")) end
				return told(result)
			end
			local opened = result.value
			if opened.is == "open" then
				look_again()
				local place = opened.place
				if not place then return told(results.failed("Can't open “" .. name .. "”: its folder isn't on this computer.")) end
				return told(results.done(place))
			end
			if not passphrase then return told(results.failed("Can't mount “" .. name .. "”: it's locked. Unlock it first.")) end
			if not opened.is_first then return told(results.failed("Can't unlock “" .. name .. "”: wrong passphrase.")) end
			steps.now(opened.go_on({ user_name = "", password = passphrase }, hear))
		end
		--: is(hear, results.Told(disks.Opened))
		steps.now(open(hear))
		return steps.running
	end
	--: is_function(open_volume, { disks.Volume, String, Optional(String), results.Told(String) }, { results.Running })

	-- space: of a volume that is mounted, where it could be asked.
	local function row_of(disk, volume, space)
		--: is(disk, disks.Disk); is(volume, Optional(disks.Volume)); is(space, Optional(disks.Space))
		local size = volume and volume.size_bytes or disk.size_bytes
		local name = volume and volume.label or volume and size_text(size) .. (volume.is_encrypted and " encrypted volume" or " volume") or disk.name
		local place, is_locked = volume and volume.place, volume ~= nil and volume.is_locked
		local state = not volume and "no file system" or place and "mounted" or is_locked and "locked" or "not mounted"
		local all_ = { text(property.names.title, name), text("drive", disk.name), text("kind", KINDS[disk.kind] or disk.kind), text("state", state), number("size_bytes", size) } --: is(all_, List(property.Property))
		local format = volume and volume.format
		if format then all_[#all_ + 1] = text("file_system", format) end
		if place then all_[#all_ + 1] = text("mounted_at", place) end
		if volume then all_[#all_ + 1] = { is = "yes or no", name = "is_encrypted", is_so = volume.is_encrypted } end
		if space and space.total_bytes > 0 then
			all_[#all_ + 1] = number("free_bytes", space.free_bytes)
			all_[#all_ + 1] = number("used_share", math.max(0, math.min(1, 1 - space.free_bytes / space.total_bytes)))
		end
		local open, close, take_out = volume and volume.open, volume and volume.close, disk.take_out
		local can_open = volume ~= nil and not is_locked and (place ~= nil or open ~= nil)
		local row = { key = key_of(volume and volume.id or "disk-" .. disk.id), name = name, properties = all_,
			open_place = volume and can_open and function(told)
				--: is(told, results.Told(String))
				if place then return results.later(tools, told, results.done(place)) end
				return open_volume(volume, name, nil, told)
			end or nil,
			unlock_place = volume and is_locked and open and function(passphrase, told)
				--: is(passphrase, String); is(told, results.Told(Nothing))
				return open_volume(volume, name, passphrase, function(result)
					if result.is == "done" then return told(results.nothing) end
					told(result)
				end)
			end or nil,
			mount_drive = volume and not is_locked and not place and open and function(told)
				--: is(told, results.Told(Nothing))
				return open_volume(volume, name, nil, function(result)
					if result.is == "done" then return told(results.nothing) end
					told(result)
				end)
			end or nil,
			unmount_drive = close and say("unmount", name, close, nil) or nil,
			eject_drive = take_out and say("eject", disk.name, take_out, disk.kind == "removable" and function() options.said("“" .. disk.name .. "” can be removed.") end or nil) or nil }
		--: is(row, rows.Row)
		local parts = { row.key, tostring(row.open_place ~= nil), tostring(row.unlock_place ~= nil), tostring(row.mount_drive ~= nil), tostring(row.unmount_drive ~= nil), tostring(row.eject_drive ~= nil) } --: is(parts, List(String))
		for _, one in ipairs(all_) do parts[#parts + 1] = one.name .. "=" .. (one.is == "text" and one.text or one.is == "number" and tostring(one.number) or one.is == "yes or no" and tostring(one.is_so) or "") end
		local own = { row = row, written = table.concat(parts, "\n"), is_told = TOLD[disk.kind] == true and (row.open_place ~= nil or row.unlock_place ~= nil) } --: is(own, Known)
		return own
	end
	--: is_function(row_of, { disks.Disk, Optional(disks.Volume), Optional(disks.Space) }, { Known })

	-- The rows of these disks, once the free space of each mounted volume is known.
	local function rows_of(found, done)
		--: is(found, List(disks.Disk)); is(done, Function({ List(Known) }, {}))
		local out, left = {}, 1 --: is(out, List(Known))
		local function finish()
			left = left - 1
			if left == 0 then done(out) end
		end
		--: is_function(finish, {}, {})
		for _, disk in ipairs(found) do
			-- A disk that is built in and has nothing to open is nothing a person can do anything with here.
			if #disk.volumes == 0 and disk.kind ~= "internal" then out[#out + 1] = row_of(disk, nil, nil) end
			for _, volume in ipairs(disk.volumes) do
				local at = #out + 1
				out[at] = row_of(disk, volume, nil)
				local find_space = volume.find_space
				if find_space then
					left = left + 1
					find_space(function(space)
						if space.is ~= "done" then return finish() end
						out[at] = row_of(disk, volume, space.value)
						finish()
					end)
				end
			end
		end
		finish()
	end
	--: is_function(rows_of, { List(disks.Disk), Function({ List(Known) }, {}) }, {})

	-- Takes these as what there is now, and tells those who follow what is different.
	local function take(now)
		--: is(now, List(Known))
		local changes, new, was_listed = { rows = {}, gone = {} }, {}, is_listed --: is(changes, rows.Changes); is(new, Map(String, Known))
		local came = {} --: is(came, List(Known))
		for _, one in ipairs(now) do
			local key = one.row.key
			if not new[key] then
				new[key] = one
				local before = known[key]
				if not before or before.written ~= one.written then changes.rows[#changes.rows + 1] = one.row end
				if not before and one.is_told then came[#came + 1] = one end
			end
		end
		for key in pairs(known) do if not new[key] then changes.gone[#changes.gone + 1] = key end end
		known, is_listed = new, true
		if not was_listed then return end
		if #changes.rows > 0 or #changes.gone > 0 then for _, follower in ipairs({ unpack(followers) }) do follower.heard(changes) end end
		for _, one in ipairs(came) do for _, hear in ipairs({ unpack(watchers) }) do hear(one.row.key, one.row.name) end end
	end
	--: is_function(take, { List(Known) }, {})

	local function look(done)
		--: is(done, Function({ Optional(String) }, {}))
		return all.list(function(listed)
			if listed.is ~= "done" then return done(results.why(listed)) end
			rows_of(listed.value, function(now)
				take(now)
				done(nil)
			end)
		end)
	end
	--: is_function(look, { Function({ Optional(String) }, {}) }, { results.Running })

	local is_looking, wants_more = false, false
	look_again = function()
		if not stop_following then return end
		if is_looking then
			wants_more = true
			return
		end
		is_looking, wants_more = true, false
		look(function()
			is_looking = false
			if wants_more then look_again() end
		end)
	end
	local is_ticking = false
	local function tick()
		if not stop_following or #followers == 0 then
			is_ticking = false
			return
		end
		look_again()
		tools.wake(tick, tools.now_ms() + options.again_ms)
	end
	--: is_function(tick, {}, {})
	local function begin()
		if stop_following then return end
		local follow, stop = all.follow, function() end
		stop_following = function()
			stop()
			tools.wake(tick, nil)
			is_ticking = false
		end
		if follow then
			stop = follow({ started = function() end, interrupted = function() end, heard = function(found)
				--: is(found, List(disks.Disk))
				rows_of(found, take)
			end }).stop
		end
	end
	--: is_function(begin, {}, {})
	local function end_if_alone()
		local stop = stop_following
		if #followers > 0 or #watchers > 0 or not stop then return end
		stop_following = nil
		stop()
	end
	--: is_function(end_if_alone, {}, {})

	local listing = { list = function(told)
		--: is(told, results.Told(results.Part(rows.Row)))
		local is_over = false
		local running = look(function(why)
			if is_over then return end
			is_over = true
			if why then return told(results.failed("Can't list drives: " .. why:gsub("%.+$", "") .. ".")) end
			local found = {} --: is(found, List(rows.Row))
			for _, one in pairs(known) do found[#found + 1] = one.row end
			table.sort(found, function(a, b) return a.key < b.key end)
			told(results.part(found, nil, {}))
		end)
		return { stop = function()
			if is_over then return end
			is_over = true
			running.stop()
			told({ is = "stopped" })
		end }
	end, find_one = function(key, told)
		--: is(key, String)
		--: is(told, results.Told(Optional(rows.Row)))
		local is_over = false
		-- Looked at each time: what can be done with a volume is another thing after each action.
		local running = look(function()
			if is_over then return end
			is_over = true
			local one = known[key]
			told(results.done(one and one.row or nil))
		end)
		return { stop = function()
			if is_over then return end
			is_over = true
			running.stop()
			told({ is = "stopped" })
		end }
	end, follow_changes = function(follower)
		--: is(follower, results.Follower(rows.Changes))
		followers[#followers + 1] = follower
		follower.started({ can_have_missed_some = false })
		begin()
		if not is_ticking then
			is_ticking = true
			tools.wake(tick, tools.now_ms() + options.again_ms)
		end
		return { stop = function()
			for i, one in ipairs(followers) do
				if one == follower then
					table.remove(followers, i)
					break
				end
			end
			end_if_alone()
		end }
	end }
	--: is(listing, rows.Listing)

	local add_image = all.add_image
	local function mount_image(path, told)
		--: is(path, String); is(told, results.Told(String))
		local name, steps = path:match("[^/]*$") or path, results.steps()
		if not add_image then return results.later(tools, told, results.failed("Can't mount “" .. name .. "”: not supported on this computer.")) end
		local function fail(trouble)
			--: is(trouble, results.Trouble)
			if trouble.is == "failed" or trouble.is == "not now" then return told(results.failed("Can't mount “" .. name .. "”: " .. reason(trouble) .. ".")) end
			told(trouble)
		end
		--: is_function(fail, { results.Trouble }, {})
		steps.now(add_image(path, function(added)
			if added.is ~= "done" then return fail(added) end
			-- The disk is there at once; what is on it is known a moment later, when the system has looked at it.
			local tries = 0
			local function find()
				tries = tries + 1
				steps.now(all.list(function(listed)
					if listed.is ~= "done" then return fail(listed) end
					local disk = nil --: is(disk, Optional(disks.Disk))
					for _, one in ipairs(listed.value) do if one.id == added.value then disk = one end end
					local volume = nil --: is(volume, Optional(disks.Volume))
					for _, one in ipairs(disk and disk.volumes or {}) do if not volume and (one.place or one.open) then volume = one end end
					if disk and volume then
						local place = volume.place
						if place then return told(results.done(place)) end
						return steps.now(open_volume(volume, name, nil, told))
					end
					if tries < 10 then
						local again = function() find() end
						steps.now({ stop = function() tools.wake(again, nil) end })
						return tools.wake(again, tools.now_ms() + 200)
					end
					local take_out = disk and disk.take_out
					local function give_up() told(results.failed("Can't mount “" .. name .. "”: no file system found.")) end
					--: is_function(give_up, {}, {})
					if take_out then return steps.now(take_out(function() give_up() end)) end
					give_up()
				end))
			end
			--: is_function(find, {}, {})
			find()
		end))
		return steps.running
	end
	--: is_function(mount_image, { String, results.Told(String) }, { results.Running })

	local made = { listing = listing, mount_image = add_image and mount_image or nil, watch_new = function(heard)
		--: is(heard, Function({ String, String }, {}))
		watchers[#watchers + 1] = heard
		-- What is there now isn't new. Where the disks can't be listed, nothing is followed for this.
		look(function(why)
			local is_watched = false
			for _, one in ipairs(watchers) do is_watched = is_watched or one == heard end
			if not why and is_watched then begin() end
		end)
		return function()
			for i, one in ipairs(watchers) do
				if one == heard then
					table.remove(watchers, i)
					break
				end
			end
			end_if_alone()
		end
	end }
	--: is(made, Made)
	return made
end
