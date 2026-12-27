-- Previews of things for lists. Each is made when it's first shown, by the first Way that supports it, a few at a time. Only a limited number is kept.
--
--   smalls({ reach, types, ways, side, most_bytes, target_of }) -> { small, small_at, of_bytes, again, forget }
--     of_bytes(name, begins, bytes, told): the preview of a file with this content (begins: its first way.BEGINS bytes) that doesn't exist yet: told(small), or told(nil)
--     small(thing) -> its preview, or nil if it isn't ready or there is none. Whoever calls it while drawing is notified when it's ready
--     small_at(at): the same for the thing with that address
--     again(things): makes new previews, and shows the old ones until then. For links, it looks at what they lead to again
--     again_where(is_meant): the same for every thing that a preview was asked for and whose address is meant, such as those of a server that is back
--     forget(paths): these files were permanently deleted, so what is kept of them is, too
--     side(): the maximum size of a picture, in device pixels. most_bytes: only the beginning of larger files is read
--     target_of(at): as in everything.program: a link looks like what it leads to
--     glance: of everything.listed_here; nil: folders are listed
--     kept: where the pictures of Ways with keeps_small are kept on the disk between two starts (everything.starting.thumbnails), or nil
--   Folders aren't watched for their previews: there is a new preview once the list with a folder was read again and its date is another one.
local changes = require("things.changes")
local described = require("web.described")
local json = require("web.json")
local listed = require("everything.listed")
local reaching = require("everything.reach")
local results = require("results")
local texts = require("unicode.texts")
local thing = require("everything.thing")
local way = require("everything.way")

--: local Json = json.Json
--: Kept = { around = Function({ String, Function({ String, Function({ results.Told(String) }, {}), Number, Function({ Optional(way.Small) }, {}), way.SmallOf }, {}) }, { Function({ String, Function({ results.Told(String) }, {}), Number, Function({ Optional(way.Small) }, {}), way.SmallOf }, {}) }), forget = Function({ List(String) }, {}) }
--: Options = { kept = Optional(Kept), glance = Optional(Function({ String, Number, Function({ Optional(listed.Glance) }, {}) }, {})), reach = reaching.Reach, types = described.Types, ways = List(way.Way), side = Function({}, { Number }), most_bytes = Number, target_of = Function({ String }, { String }),
--:     looked = Function({ thing.Thing }, { String }), follow_look = Function({ Function({}, {}) }, { Function({}, {}) }) }
-- looked(one): the settings that its preview depends on, as a text; "" for none. follow_look(hear): hear() when settings changed.
--: One = { at = String, small = Optional(way.Small), number = Number, ask = Optional(Function({}, {})) }
--: Smalls = { forget = Function({ List(String) }, {}), of_bytes = Function({ String, String, String, Function({ Optional(way.Small) }, {}) }, {}), small = Function({ thing.Thing }, { Optional(way.Small) }), small_at = Function({ String }, { Optional(way.Small) }), again = Function({ List(thing.Thing) }, {}), again_where = Function({ Function({ String }, { Boolean }) }, {}) }

local KEPT, AT_ONCE = 600, 4
-- The maximum number of names in the preview of a folder.
local NAMES = 12

return function(o)
	--: is(o, Options)
	local reach, noted, known, count, last, waiting, busy = o.reach, changes.new(), {}, 0, 0, {}, 0
	--: is(known, Map(String, One)); is(waiting, List(Function({ Function({}, {}) }, {}))); is(busy, Number)
	local function go_on()
		while busy < AT_ONCE and #waiting > 0 do
			local next_ = table.remove(waiting, 1)
			busy = busy + 1
			if next_ then
				next_(function()
					busy = busy - 1
					go_on()
				end)
			end
		end
	end
	--: is_function(go_on, {}, {})
	local function find(one, told, done)
		--: is(one, thing.Thing)
		--: is(told, Function({ Optional(way.Small) }, {})); is(done, Function({}, {}))
		local file, content = thing.part(o.types, one, "files.file.File"), nil
		--: is(content, Optional(results.Result(String)))
		local folder = thing.part(o.types, one, "folders.folder.Folder")
		if folder then
			-- The preview of a folder is a list of its content.
			local function list(given)
				--: is(given, Optional(listed.Glance))
				if given then
					told({ picture = nil, text = table.concat(given.names, "\n"), way = "folder", count = given.count })
					return done()
				end
				thing.list(reach, o.types, folder.at, function(all)
					local names = {} --: is(names, List(String))
					for _, each in ipairs(all or {}) do if not thing.is_hidden(each) then names[#names + 1] = each.name end end
					table.sort(names, function(a, b) return texts.fold(a) < texts.fold(b) end)
					local seen = {} --: is(seen, List(String))
					for i, name in ipairs(names) do if i <= NAMES then seen[#seen + 1] = name end end
					told({ picture = nil, text = table.concat(seen, "\n"), way = "folder", count = #names })
					done()
				end)
			end
			--: is_function(list, { Optional(listed.Glance) }, {})
			local glance = o.glance
			if glance then return glance(folder.at, NAMES, list) end
			return list(nil)
		end
		if not file then
			-- A thing that is no file, such as a row of a list: the Way that shows its type makes the preview from what the thing has, and there is nothing to read.
			for _, own in ipairs(o.ways) do
				local small, part = own.small, thing.part(o.types, one, own.shows)
				if small and part then
					local of = { at = one.at, name = one.name, reach = reach, types = o.types, part = part } --: is(of, way.SmallOf)
					return small("", function(hear) hear(results.failed("It isn't a file.")) end, o.side(), function(found)
						if found then
							found.way = own.id
							told(found)
						end
						done()
					end, of)
				end
			end
			return done()
		end
		local file_at, size = file.seen, file.value.size_bytes
		local function read(hear)
			--: is(hear, results.Told(String))
			local there = content
			if there then return hear(there) end
			if type(size) ~= "number" or size > o.most_bytes then return hear(results.failed("The file is too large.")) end
			reach.call(file_at, "read", nil, function(got)
				local value = got.is == "done" and got.value.value or nil
				if type(value) ~= "string" then return hear(results.failed("Can't read the file.")) end
				local result = results.done(value) --: is(result, results.Result(String))
				content = result
				hear(result)
			end)
		end
		reach.call(file_at, "read_part", { is = "object", fields = { from_byte = 0, count_bytes = way.BEGINS } }, function(got)
			local begins = got.is == "done" and got.value.value or nil
			if type(begins) ~= "string" then return done() end
			local last = 0
			local function ask()
				last = last + 1
				local own = o.ways[last]
				if not own then return done() end
				local small = own.small
				local part = thing.part(o.types, one, own.shows)
				if not small or not part then return ask() end
				local of = { at = one.at, name = one.name, reach = reach, types = o.types, part = part } --: is(of, way.SmallOf)
				local is_told = false
				local function got(found)
					--: is(found, Optional(way.Small))
					-- A Way can tell a better preview of the same thing later (way.small).
					if is_told then
						if found then
							found.way = own.id
							told(found)
						end
						return
					end
					if not found then return ask() end
					is_told = true
					found.way = own.id
					told(found)
					done()
				end
				local kept = o.kept
				if kept and own.keeps_small and own.keeps_small(begins, one.name) then small = kept.around(one.at, small) end
				small(begins, read, o.side(), got, of)
			end
			--: is_function(ask, {}, {})
			ask()
		end)
	end
	o.follow_look(function() noted:wrote("looked") end)
	-- Changed content needs a new preview.
	local function key_of(one)
		--: is(one, thing.Thing)
		local folder = thing.part(o.types, one, "folders.folder.Folder")
		local own = thing.part(o.types, one, "files.file.File") or folder
		if not own then return one.at .. " " .. one.seen end
		local told_by = thing.told_by(one)
		local changed, size = own.value.changed_at_unix_seconds, own.value.size_bytes
		local key = one.at --: is(key, String)
		if told_by then key = key .. " " .. told_by end
		-- For a folder, told_by doesn't tell whether its content has changed.
		if folder then changed = one.value.changed_at_unix_seconds end
		if not told_by or folder then
			if type(changed) == "number" then key = key .. " " .. changed end
			if type(size) == "number" then key = key .. " " .. size .. " B" end
		end
		local looked = o.looked(one)
		if looked ~= "" then
			noted:read("looked")
			key = key .. " " .. looked
		end
		return key
	end
	--: is_function(key_of, { thing.Thing }, { Optional(String) })
	-- By address: the key of the preview that was made last.
	local latest = {} --: is(latest, Map(String, String))
	local leads = {} --: is(leads, Map(String, String))
	local small_at
	local function small_of(one)
		--: is(one, thing.Thing)
		if one.type == thing.LINK then
			local to = leads[one.at] or o.target_of(one.at)
			leads[one.at] = to
			return to ~= one.at and small_at(to) or nil
		end
		local key = key_of(one)
		if not key then return nil end
		noted:read(key)
		local there = known[key]
		last = last + 1
		if there then
			there.number = last
			return there.small
		end
		-- What it looked like before is shown until the new one is there.
		local before = known[latest[one.at] or ""]
		latest[one.at] = key
		local new = { at = one.at, small = before and before.small, number = last, ask = nil } --: is(new, One)
		known[key], count = new, count + 1
		if count > KEPT then
			local all = {} --: is(all, List(Number))
			for _, each in pairs(known) do all[#all + 1] = each.number end
			table.sort(all)
			local least = all[KEPT / 2] or 0
			for name, each in pairs(known) do
				if each.number < least then
					known[name], count = nil, count - 1
					if latest[each.at] == name then latest[each.at] = nil end
				end
			end
		end
		local function ask()
			waiting[#waiting + 1] = function(done)
				local found, is_done = nil, false --: is(found, Optional(way.Small))
				find(one, function(small)
					found = small
					-- A better one that comes later takes its place.
					if is_done then
						new.small = small
						noted:wrote(key)
					end
				end, function()
					is_done = true
					new.small = found
					noted:wrote(key)
					done()
				end)
			end
			go_on()
		end
		--: is_function(ask, {}, {})
		new.ask = ask
		ask()
		return new.small
	end
	--: is_function(small_of, { thing.Thing }, { Optional(way.Small) })
	local by_at, asked = {}, {} --: is(by_at, Map(String, thing.Thing)); is(asked, Set(String))
	local function look_at(at)
		--: is(at, String)
		if asked[at] then return end
		asked[at] = true
		reach.find(at, function(found)
			-- One that isn't there isn't asked for again at each frame.
			if found.is ~= "done" then return end
			local own, seen = thing.read(o.types, found.value.type, found.value.value), found.value.at
			if not own then return end
			asked[at] = nil
			by_at[at] = { at = at, seen = seen, type = own.type, name = own.name, value = own.value, can = own.can }
			noted:wrote("at " .. at)
		end)
	end
	--: is_function(look_at, { String }, {})
	function small_at(at)
		--: is(at, String)
		noted:read("at " .. at)
		local one = by_at[at]
		if one then return small_of(one) end
		look_at(at)
		return nil
	end
	--: is_function(small_at, { String }, { Optional(way.Small) })
	-- Of something that has no file yet.
	local function of_bytes(name, begins, bytes, told)
		--: is(name, String); is(begins, String); is(bytes, String); is(told, Function({ Optional(way.Small) }, {}))
		local nowhere, last = { at = "", seen = "", type = "files.file.File", name = name, value = {}, can = {} }, 0 --: is(nowhere, thing.Thing)
		local function ask()
			last = last + 1
			local own = o.ways[last]
			if not own then return told(nil) end
			local small = own.small
			if not small or own.shows ~= nowhere.type then return ask() end
			small(begins, function(hear) hear(results.done(bytes)) end, o.side(), function(found)
				if not found then return ask() end
				found.way = own.id
				told(found)
			end, { at = "", name = name, reach = reach, types = o.types, part = nowhere })
		end
		--: is_function(ask, {}, {})
		ask()
	end
	--: is_function(of_bytes, { String, String, String, Function({ Optional(way.Small) }, {}) }, {})
	local smalls = { forget = function(paths)
		local kept = o.kept
		if kept then kept.forget(paths) end
	end, of_bytes = of_bytes, small = small_of, small_at = small_at, again = function(all)
		for _, one in ipairs(all) do
			local to = leads[one.at]
			leads[one.at] = nil
			if to and by_at[to] then look_at(to) end
			local there = known[key_of(one) or ""]
			local ask = there and there.ask
			if ask then ask() end
		end
	end, again_where = function(is_meant)
		for _, one in pairs(known) do
			local ask = one.ask
			if ask and is_meant(one.at) then ask() end
		end
	end } --: is(smalls, Smalls)
	return smalls
end
