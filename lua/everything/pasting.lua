-- Cutting, copying and pasting things, and adding files, from any window: the same on the desktop and in a page.
--
--   pasting.new(options) -> Pasting. options:
--     work: everything.doing's Doing. key(at): the same for all addresses of a thing
--     cancel_key(): how the shortcut for canceling is shown, or nil. busy(by): that many more things are being done, or fewer, for which the program goes on
--     own_folder(told): the address of the folder for what is pasted without a target: told(address, ""), or told(nil, why). open(at, name, told, spot): in a window
--   Pasting: cut: thing_window's Cutting. stop_copying(from): what was started in that window -> whether there was anything
--     add(name, content, folder_at, from, told, said, properties, spot, opens): a new file. spot: where its window should be, if it's opened. Without a folder, it's added to own_folder and opened. opens: it's opened in any case. told: its window, if it was opened, or why not; or nil. said: as in thing_window's Program
--     copy(things, folder_at, from, told), move(things, folder_at, from, told): with the progress shown in that window
--     unpack(things, from, told): each archive to where it is, one after the other; told for each
--     is_inside(at): whether the thing there is in an archive, out of which a drag copies (docs/archives.md)
--     download(address, folder_at, from, opens): the file at that address of the web, opened if `opens`; nil: not possible on this system
--     put(text, folder_at, from, spot): what was cut, copied or dragged in this program, as everything.handed wrote it
local changes = require("things.changes")
local described = require("web.described")
local doing = require("everything.doing")
local handed = require("everything.handed")
local property = require("finding.property")
local reaching = require("everything.reach")
local results = require("results")
local presentations = require("everything.presentation")
local thing = require("everything.thing")
local thing_windows = require("everything.thing_window")

local M = {}

--: local Thing = thing.Thing
--: local Own = thing_windows.Own
--: Opened = Function({ Optional(Own), String }, {})
--: Options = { is_inside = Function({ String }, { Boolean }), reach = reaching.Reach, types = described.Types, work = doing.Doing, key = Function({ String }, { String }), cancel_key = Function({}, { Optional(String) }), busy = Function({ Number }, {}), download = Optional(Function({ String, Function({ Optional(Downloaded), Optional(String) }, {}) }, { results.Running })), log = Function({ String }, {}), wake = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }), own_folder = Function({ Function({ Optional(String), String }, {}) }, {}), open = Function({ String, String, Opened, Optional(presentations.Spot) }, {}) }
--: Pasting = { unpack = Function({ List(Thing), Optional(Own), doing.Done }, {}), download = Optional(Function({ String, String, Own, Boolean }, {})), cut = thing_windows.Cutting, stop_copying = Function({ Own }, { Boolean }), add = Function({ String, doing.Content, Optional(String), Optional(Own), Optional(Opened), Optional(String), Optional(List(property.Text)), Optional(presentations.Spot), Optional(Boolean) }, {}), copy = Function({ List(Thing), String, Optional(Own), doing.Done }, {}), move = Function({ List(Thing), String, Optional(Own), doing.Done }, {}), put = Function({ String, Optional(String), Optional(Own), Optional(presentations.Spot) }, {}) }
--: Downloaded = { name = String, content = String, properties = List(property.Text) }
--: Copying = { from = Optional(Own), running = results.Running, told = doing.Done }
--: Cut = { all = List(Thing), is_in = Set(String) }

local PROGRESS_MS = 500

function M.new(o)
	--: is(o, Options)
	local reach, work, own_folder = o.reach, o.work, o.own_folder

	-- What was cut and hasn't been pasted yet, by its key.
	local cut, cut_noted = nil, changes.new() --: is(cut, Optional(Cut))
	local cutting = { has = function(at)
		cut_noted:read("all")
		return cut ~= nil and cut.is_in[o.key(at)] == true
	end, begin = function(what)
		local new = { all = what, is_in = {} } --: is(new, Cut)
		for _, one in ipairs(what) do new.is_in[o.key(one.at)] = true end
		cut = new
		cut_noted:wrote("all")
		return function()
			if cut ~= new then return end
			cut = nil
			cut_noted:wrote("all")
		end
	end, stop = function()
		local was = cut
		if not was then return nil end
		cut = nil
		cut_noted:wrote("all")
		return was.all
	end } --: is(cutting, thing_windows.Cutting)

	-- told: its window, if it was opened, or why not. said: as in thing_window's Program.
	local function add(name, content, folder_at, from, told, said, properties, spot, opens)
		--: is(spot, Optional(presentations.Spot)); is(opens, Optional(Boolean))
		--: is(said, Optional(String)); is(properties, Optional(List(property.Text)))
		--: is(name, String); is(content, doing.Content)
		--: is(folder_at, Optional(String))
		--: is(from, Optional(Own))
		--: is(told, Optional(Function({ Optional(Own), String }, {})))
		local function tell(own, why)
			--: is(own, Optional(Own)); is(why, String)
			if told then told(own, why) end
		end
		--: is_function(tell, { Optional(Own), String }, {})
		local function put(to, is_open)
			--: is(to, String); is(is_open, Boolean)
			o.busy(1)
			work.add(name, content, to, function(change, why, at)
				o.busy(-1)
				if not change then
					o.log(why)
					if from then from.say(why) end
					return tell(nil, why)
				end
				if not is_open then
					if from then from.did(change, said or "") end
					return tell(nil, "")
				end
				local _, own_name = thing.place_of(at)
				o.open(at, own_name or name, function(own, trouble)
					if own then own.did(change, said or "") end
					tell(own, trouble)
				end, spot)
			end, properties)
		end
		--: is_function(put, { String, Boolean }, {})
		if folder_at then return put(folder_at, opens == true) end
		own_folder(function(own, why)
			if own then return put(own, true) end
			o.log(why)
			tell(nil, why)
		end)
	end
	--: is_function(add, { String, doing.Content, Optional(String), Optional(Own), Optional(Function({ Optional(Own), String }, {})), Optional(String), Optional(List(property.Text)), Optional(presentations.Spot), Optional(Boolean) }, {})
	-- What is being copied, and the window that says so.
	local copying = {} --: is(copying, List(Copying))
	-- Large copies take a while, so progress is shown, and the program goes on until they're finished.
	-- how: "move", "copy" or "unpack", which has no folder_at.
	local function transfer(how, things, folder_at, from, told)
		--: is(how, String); is(things, List(Thing)); is(folder_at, String); is(from, Optional(Own)); is(told, doing.Done)
		o.busy(1)
		local files, percent, is_over = 0, nil, false --: is(percent, Optional(Number))
		local name, is_said = doing.called(how == "move" and "Moving" or how == "copy" and "Copying" or "Unpacking", things), false
		local function ended(change, why)
			is_over = true
			o.busy(-1)
			for i, one in ipairs(copying) do if one.told == told then table.remove(copying, i) break end end
			if is_said and why == "" and from then from.say("") end
			told(change, why)
		end
		--: is(ended, doing.Done)
		local running = nil --: is(running, Optional(results.Running))
		local first = things[1]
		if how == "move" then running = work.move(things, folder_at, "move", ended) elseif how == "copy" then running = work.copy(things, folder_at, ended) elseif first then running = work.unpack(first, ended) end
		if is_over or not running then return end
		copying[#copying + 1] = { from = from, running = running, told = told }
		local follow = running.follow_progress
		if follow then follow(function(progress)
			local total = progress.total
			if progress.unit == "files" then files = progress.done elseif total and total > 0 then percent = math.floor(math.min(progress.done / total, 1) * 100) end
		end) end
		local function show()
			if is_over or not from then return end
			is_said = true
			local key = o.cancel_key()
			from.say(name .. (files > 0 and ": " .. files .. (files == 1 and " file" or " files") or percent and ": " .. percent .. "%" or "") .. "…" .. (key and " To stop, press " .. key .. "." or ""))
			o.wake(show, o.now_ms() + PROGRESS_MS)
		end
		o.wake(show, o.now_ms() + PROGRESS_MS)
	end
	--: is_function(transfer, { String, List(Thing), String, Optional(Own), doing.Done }, {})
	local function copy(things, folder_at, from, told) transfer("copy", things, folder_at, from, told) end
	--: is_function(copy, { List(Thing), String, Optional(Own), doing.Done }, {})
	local function move(things, folder_at, from, told) transfer("move", things, folder_at, from, told) end
	--: is_function(move, { List(Thing), String, Optional(Own), doing.Done }, {})
	local function unpack(things, from, told)
		--: is(things, List(Thing)); is(from, Optional(Own)); is(told, doing.Done)
		local function go_on(i)
			--: is(i, Number)
			local one = things[i]
			if not one then return end
			transfer("unpack", { one }, "", from, function(change, why)
				told(change, why)
				-- What was stopped isn't followed by the next one.
				if change or why == "" then go_on(i + 1) end
			end)
		end
		--: is_function(go_on, { Number }, {})
		go_on(1)
	end
	--: is_function(unpack, { List(Thing), Optional(Own), doing.Done }, {})
	local fetch = o.download
	local function download(address, folder_at, from, opens)
		--: is(address, String); is(folder_at, String); is(from, Own); is(opens, Boolean)
		if not fetch then return end
		o.busy(1)
		local key, one = o.cancel_key(), nil --: is(one, Optional(Copying))
		local is_over = false
		local function over()
			is_over = true
			o.busy(-1)
			for i, other in ipairs(copying) do if other == one then table.remove(copying, i) break end end
		end
		from.say("Downloading…" .. (key and " To stop, press " .. key .. "." or ""))
		local running = fetch(address, function(got, why)
			over()
			if not got then return from.say("Can't download " .. address .. ": " .. (why or "unknown error")) end
			from.say("")
			add(got.name, got.content, folder_at, from, nil, nil, got.properties, nil, opens)
		end)
		if is_over then return end
		one = { from = from, running = { stop = function()
			running.stop()
			over()
			from.say("Stopped")
		end }, told = function() end }
		copying[#copying + 1] = one
	end
	--: is_function(download, { String, String, Own, Boolean }, {})
	local function stop_copying(from)
		--: is(from, Own)
		local is_any = false
		local all = {} --: is(all, List(Copying))
		for i, one in ipairs(copying) do all[i] = one end
		for _, one in ipairs(all) do
			if one.from == from then
				one.running.stop()
				is_any = true
			end
		end
		return is_any
	end
	--: is_function(stop_copying, { Own }, { Boolean })
	local function put_things(text, folder_at, from, spot)
		--: is(spot, Optional(presentations.Spot))
		--: is(text, String)
		--: is(folder_at, Optional(String))
		--: is(from, Optional(Own))
		local verb, addresses = handed.read(text)
		if not verb then return end
		local found, lost = {}, {} --: is(found, List(Thing)); is(lost, List(String))
		local function put()
			local function told(change, why)
				if from then from.did(change, why) elseif why ~= "" then o.log(why) end
			end
			--: is(told, doing.Done)
			if folder_at then
				if verb == "take" then cutting.stop() end
				-- What is dragged out of an archive stays in it, as what is dragged from another volume does elsewhere.
				local stay, go = {}, {} --: is(stay, List(Thing)); is(go, List(Thing))
				for _, one in ipairs(found) do if verb == "copy" or verb == "carry" and o.is_inside(one.at) then stay[#stay + 1] = one else go[#go + 1] = one end end
				if #stay > 0 then copy(stay, folder_at, from, told) end
				if #go > 0 then move(go, folder_at, from, told) end
			elseif verb == "copy" then
				own_folder(function(own_at, trouble)
					if not own_at then return told(nil, trouble) end
					for _, one in ipairs(found) do
						copy({ one }, own_at, from, function(change, why)
							local brought = change and change.brought
							local new = brought and brought(true)[1]
							if not change or not new then return told(change, why) end
							o.open(thing.in_folder(reach, new.folder_at, new.name), new.name, function(own, not_opened)
								if own then own.did(change, why) else told(change, not_opened) end
							end)
						end)
					end
				end)
			elseif verb == "carry" then
				-- Dropped where there's no folder, they only open.
				for _, one in ipairs(found) do o.open(one.at, one.name, function(own, why) if not own then told(nil, why) end end, spot) end
			elseif verb == "take" then told(nil, "Files can only be moved into a folder.") end
			if #lost > 0 then told(nil, table.concat(lost, " ")) end
		end
		local function ask(i)
			--: is(i, Number)
			local at = addresses[i]
			if not at then return put() end
			local place = thing.place(at)
			-- Copying uses the current content. Moving only applies to the version that was cut.
			reach.find(verb == "copy" and place or at, function(there)
				if there.is == "done" then
					local one = thing.read(o.types, there.value.type, there.value.value)
					if one then found[#found + 1] = { at = place, seen = there.value.at, type = one.type, name = one.name, value = one.value, can = one.can } end
					return ask(i + 1)
				end
				local _, name = thing.place_of(place)
				reach.find(place, function(other)
					-- A folder has another address with each file in it, but it's still the one that was cut.
					local own, now = nil, other.is == "done" and thing.read(o.types, other.value.type, other.value.value) or nil --: is(own, Optional(Thing))
					for _, one in ipairs(verb == "take" and cut and cut.all or {}) do if o.key(one.at) == o.key(place) then own = one end end
					if other.is == "done" and own and now and thing.part(o.types, now, "folders.folder.Folder") and thing.told_by(now) and thing.told_by(now) == thing.told_by(own) then
						found[#found + 1] = { at = place, seen = other.value.at, type = now.type, name = now.name, value = now.value, can = now.can }
						return ask(i + 1)
					end
					local called = "“" .. (name or "It") .. "”"
					lost[#lost + 1] = other.is == "done" and called .. " was changed or replaced after it was cut, so it wasn't moved." or called .. " no longer exists."
					ask(i + 1)
				end)
			end)
		end
		--: is_function(ask, { Number }, {})
		ask(1)
	end

	--: is_function(put_things, { String, Optional(String), Optional(Own), Optional(presentations.Spot) }, {})

	local pasting = { unpack = unpack, download = fetch and download or nil, cut = cutting, stop_copying = stop_copying, add = add, copy = copy, move = move, put = put_things } --: is(pasting, Pasting)
	return pasting
end
--: is_function(M.new, { Options }, { Pasting })

return M
