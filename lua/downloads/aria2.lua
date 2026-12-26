-- Downloads by aria2 (https://aria2.github.io/manual/en/html/aria2c.html#rpc-interface), of files and torrents.
--
--   aria2({ tools, ask, secret, folder, directory, poll_ms }) -> Downloads
--     ask: net.json_rpc's. secret: what it was started with (--rpc-secret). directory: where it puts files. folder: a folder.Folder of the same, as aria2 itself leaves what
--     isn't complete of what is removed
-- It keeps its list only as long as it runs, unless it's started with --save-session and --input-file. A torrent by magnet is two of its downloads, one after the other; here
-- it's one. After a restart it says of what is paused that nothing is there, until that goes on, which it does from where it was.
local downloads = require("downloads.download")
local folders = require("folders.folder")
local hash = require("web.hash")
local json = require("web.json")
local json_rpc = require("net.json_rpc")
local results = require("results")
local schema = require("net.schema")

--: local Json = json.Json
--: local Running = results.Running
--: local Nothing = results.Nothing
--: Options = { tools = results.Tools, ask = json_rpc.Ask, secret = String, folder = folders.Folder, directory = String, poll_ms = Number }
--: Known = { id = String, state = downloads.State, next_id = Optional(String), is_only_about = Boolean, is_over = Boolean }
--: Fail = Function({ results.Trouble }, {})
--: extends(results.Told(T), Fail)

local STATES = { active = "loading", waiting = "waiting", paused = "paused", error = "failed", complete = "complete", removed = "failed" }
--: is(STATES, Map(String, OneOf("waiting", "loading", "paused", "complete", "failed")))

local TRIES = 100

local function field(value, name)
	--: is(value, Optional(Json))
	--: is(name, String)
	local own = value ~= nil and schema.fields(value) or nil
	return own and own[name]
end
--: is_function(field, { Optional(Json), String }, { Optional(Json) })
-- For what has an answer in which nothing is of interest.
local function done(told)
	--: is(told, results.Told(Nothing))
	return function(result)
		--: is(result, results.Result(Json))
		if result.is == "done" then told(results.nothing) else told(result) end
	end
end
--: is_function(done, { results.Told(Nothing) }, { results.Told(Json) })

return function(options)
	--: is(options, Options)
	local tools = options.tools
	local function ask(method, arguments, is_change, told)
		--: is(method, String)
		--: is(arguments, List(Json))
		--: is(is_change, Boolean)
		--: is(told, results.Told(Json))
		local all = { "token:" .. options.secret }
		--: is(all, List(Json))
		for _, one in ipairs(arguments) do all[#all + 1] = one end
		return options.ask("aria2." .. method, { is = "list", items = all }, is_change, told)
	end
	--: is_function(ask, { String, List(Json), Boolean, results.Told(Json) }, { Running })
	local function count(value)
		--: is(value, Optional(Json))
		return tonumber(schema.text(value) or "") or 0
	end
	--: is_function(count, { Optional(Json) }, { Number })
	local function known_of(value)
		--: is(value, Json)
		local own = schema.fields(value) or {}
		--: is(own, schema.Fields)
		local files, first = {}, nil
		--: is(files, List(downloads.LoadedFile)); is(first, Optional(String))
		local torrent = schema.fields(own.bittorrent)
		local info = torrent and schema.fields(torrent.info)
		local is_only_about = false
		for _, one in ipairs(schema.items(own.files) or {}) do
			local file = schema.fields(one)
			local path = file and schema.text(file.path) or ""
			if path:find("^%[METADATA%]") then is_only_about = true end
			if file and path:sub(1, #options.directory + 1) == options.directory .. "/" then files[#files + 1] = { path = path:sub(#options.directory + 2), size_bytes = count(file.length), done_bytes = count(file.completedLength) } end
			for _, each in ipairs(file and schema.items(file.uris) or {}) do
				local from = schema.fields(each)
				first = first or from and schema.text(from.uri)
			end
		end
		local one = files[1]
		local is = STATES[schema.text(own.status) or ""] or "waiting"
		local total, done = count(own.totalLength), count(own.completedLength)
		local is_shared = own.seeder == "true" and is == "loading"
		-- It stays "active" while it gives it to others.
		if is_shared or is == "paused" and total > 0 and done == total then is = "complete" end
		local followers = schema.items(own.followedBy)
		return { id = schema.text(own.gid) or "", next_id = followers and schema.text(followers[1]), is_only_about = is_only_about, is_over = own.status == "complete" or own.status == "error" or own.status == "removed", state = { is = is, why = schema.text(own.errorMessage) or "",
			name = info and schema.text(info.name) or one and one.path:match("[^/]*$") or first or "", done_bytes = is_only_about and 0 or done, total_bytes = total > 0 and not is_only_about and total or nil, is_shared = is_shared, files = files } }
	end
	--: is_function(known_of, { Json }, { Known })
	-- The one that counts now: what follows a torrent's description.
	local function look(id, told)
		--: is(id, String)
		--: is(told, results.Told(Known))
		local steps = results.steps()
		local function go(at)
			--: is(at, String)
			steps.now(ask("tellStatus", { at }, false, function(result)
				if result.is ~= "done" then return told(result) end
				local known = known_of(result.value)
				local next_id = known.next_id
				if next_id then return go(next_id) end
				if known.is_only_about and known.state.is == "complete" then known.state.is = "waiting" end
				told(results.done(known))
			end))
		end
		--: is_function(go, { String }, {})
		go(id)
		return steps.running
	end
	--: is_function(look, { String, results.Told(Known) }, { Running })

	local function simple(method, id, told)
		--: is(method, String)
		--: is(id, String)
		--: is(told, results.Told(Nothing))
		return ask(method, { id }, true, done(told))
	end
	--: is_function(simple, { String, String, results.Told(Nothing) }, { Running })
	-- address: where it's from, as long as anybody knows: aria2 forgets it once it failed.
	-- saved: the file in which it keeps the torrent that it was handed (--rpc-save-upload-metadata), if that's known.
	local function download_of(first_id, address, saved)
		--: is(first_id, String)
		--: is(address, Optional(String))
		--: is(saved, Optional(String))
		local function read_state(told)
			--: is(told, results.Told(downloads.State))
			return look(first_id, function(result)
				if result.is == "done" then told(results.done(result.value.state)) else told(result) end
			end)
		end
		--: is_function(read_state, { results.Told(downloads.State) }, { Running })
		local function changing(told, change)
			--: is(told, results.Told(Nothing))
			--: is(change, Function({ results.Steps, Known }, {}))
			local steps = results.steps()
			steps.now(look(first_id, function(result)
				if result.is ~= "done" then return told(result) end
				if steps.is_stopped() then return told({ is = "stopped" }) end
				change(steps, result.value)
			end))
			return steps.running
		end
		--: is_function(changing, { results.Told(Nothing), Function({ results.Steps, Known }, {}) }, { Running })
		return { read_state = read_state, follow = function(follower) return downloads.following(tools, read_state, options.poll_ms, follower) end, pause = function(told)
			return changing(told, function(steps, known)
				local state = known.state
				if state.is == "paused" or state.is == "failed" or state.is == "complete" and not state.is_shared then return told(results.nothing) end
				steps.now(simple("forcePause", known.id, told))
			end)
		end, go_on = function(told)
			return changing(told, function(steps, known)
				if known.state.is == "paused" or known.state.is == "complete" then
					-- "complete" and not paused has nothing to go on with, which it calls an error.
					return steps.now(simple("unpause", known.id, function(result) told(known.state.is == "complete" and result.is == "failed" and results.nothing or result) end))
				end
				if known.state.is ~= "failed" then return told(results.nothing) end
				-- What failed can't go on there, but what it has is found again by a new one that takes its place.
				if not address then return told(results.failed("aria2 doesn't know any more where it's from")) end
				steps.now(ask("addUri", { { is = "list", items = { address } }, { is = "object", fields = { dir = options.directory, continue = "true" } } }, true, function(added)
					if added.is ~= "done" then return told(added) end
					local old = known.id
					first_id = schema.text(added.value) or first_id
					steps.now(simple("removeDownloadResult", old, told))
				end))
			end)
		end, remove = function(told)
			local steps, left = results.steps(), { saved }
			--: is(left, List(String))
			local function clean(result)
				--: is(result, results.Result(Nothing))
				if result.is ~= "done" then return told(result) end
				local path = table.remove(left)
				if path then steps.now(downloads.remove_file(options.folder, path, clean)) else told(results.nothing) end
			end
			--: is(clean, results.Told(Nothing))
			-- It lets go of one only after a moment, in which it can be nowhere.
			local function go(tries, why)
				--: is(tries, Number)
				--: is(why, String)
				if tries == 0 then return told(results.failed(why)) end
				local function again(result)
					--: is(result, results.Result(Nothing))
					if result.is ~= "done" and result.is ~= "failed" then return told(result) end
					local next_why = result.is == "failed" and result.why or "it doesn't let go of it"
					tools.wake(function() go(tries - 1, next_why) end, tools.now_ms() + 50)
				end
				--: is(again, results.Told(Nothing))
				steps.now(look(first_id, function(result)
					if result.is == "failed" and tries < TRIES then return clean(results.nothing) end
					if result.is ~= "done" then return told(result) end
					local known = result.value
					if known.state.is ~= "complete" and #left < 2 then
						for _, one in ipairs(known.state.files) do left[#left + 1] = one.path end
						local one = known.state.files[1]
						-- What it knows of an unfinished one lies beside it, named like the torrent if there's one.
						if one then left[#left + 1] = (one.path:match("^([^/]*)/") or one.path) .. ".aria2" end
					end
					if not known.is_over then return steps.now(simple("forceRemove", known.id, again)) end
					steps.now(simple("removeDownloadResult", known.id, function(removed)
						if removed.is ~= "done" then return again(removed) end
						if known.id ~= first_id then return steps.now(simple("removeDownloadResult", first_id, function() clean(results.nothing) end)) end
						clean(results.nothing)
					end))
				end))
			end
			--: is_function(go, { Number, String }, {})
			go(TRIES, "")
			return steps.running
		end }
	end
	--: is_function(download_of, { String, Optional(String), Optional(String) }, { downloads.Download })
	local function add(method, arguments, address, saved, told)
		--: is(method, String)
		--: is(arguments, List(Json))
		--: is(address, Optional(String))
		--: is(saved, Optional(String))
		--: is(told, results.Told(downloads.Download))
		return ask(method, arguments, true, function(result)
			if result.is ~= "done" then return told(result) end
			told(results.done(download_of(schema.text(result.value) or "", address, saved)))
		end)
	end
	--: is_function(add, { String, List(Json), Optional(String), Optional(String), results.Told(downloads.Download) }, { Running })
	-- That a file with this name is there already isn't a reason to write into it.
	local SETTINGS = { is = "object", fields = { dir = options.directory, ["auto-file-renaming"] = "true", ["allow-overwrite"] = "false" } } --: is(SETTINGS, Json)
	return { start = function(address, told) return add("addUri", { { is = "list", items = { address } }, SETTINGS }, address, nil, told) end,
		start_torrent = function(content, told) return add("addTorrent", { hash.base64(content), { is = "list", items = {} }, SETTINGS }, nil, hash.hex(hash.sha1(content)) .. ".torrent", told) end,
		list = function(told)
			local steps, all, skipped = results.steps(), {}, {}
			--: is(all, List(downloads.Download)); is(skipped, Set(String))
			local kinds = { { "tellActive" }, { "tellWaiting", 0, 1000 }, { "tellStopped", 0, 1000 } }
			--: is(kinds, List(List(Json)))
			local rows = {}
			--: is(rows, List(Json))
			local function go(i)
				--: is(i, Number)
				local kind = kinds[i]
				if not kind then
					for _, one in ipairs(rows) do for _, id in ipairs(schema.items(field(one, "followedBy")) or {}) do skipped[schema.text(id) or ""] = true end end
					for _, one in ipairs(rows) do
						local id = schema.text(field(one, "gid")) or ""
						if not skipped[id] then all[#all + 1] = download_of(id, nil, nil) end
					end
					return told(results.done(all))
				end
				steps.now(ask(schema.text(kind[1]) or "", { unpack(kind, 2) }, false, function(result)
					if result.is ~= "done" then return told(result) end
					for _, one in ipairs(schema.items(result.value) or {}) do rows[#rows + 1] = one end
					go(i + 1)
				end))
			end
			--: is_function(go, { Number }, {})
			go(1)
			return steps.running
		end,
		limit_speed = function(bytes_per_second, told)
			return ask("changeGlobalOption", { { is = "object", fields = { ["max-overall-download-limit"] = ("%d"):format(bytes_per_second or 0) } } }, true, done(told))
		end }
end
