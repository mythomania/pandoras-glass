-- Channels, lists and single films of the many sites that yt-dlp knows (https://github.com/yt-dlp/yt-dlp), as feeds.
--
--   yt_dlp({ tools, program, environment, address, place, folder, every_ms }) -> a feed.Feed. program: linux.commands' Program of yt-dlp. address: as text
--     place: a commands.places' Place of a folder for this alone, in which it writes what is saved, before that gets to where it should. folder: a folder.Folder of the same
--     every_ms: how often it's asked for new ones. Each time a program starts and the site is asked, so minutes at least
-- It says the length and the day only where the list of the site has them. Nothing of the user's settings of yt-dlp counts, and it keeps nothing.
local commands = require("commands.running")
local feeds = require("feeds.feed")
local folders = require("folders.folder")
local keys = require("finding.keys")
local json = require("web.json")
local places = require("commands.places")
local results = require("results")
local schema = require("net.schema")
local yt_dlp = require("commands.made.yt_dlp")

--: local Json = json.Json
--: local Running = results.Running
--: Options = { tools = results.Tools, program = commands.Program, environment = List(String), address = String, place = places.Place, folder = folders.Folder, every_ms = Number }
--: Read = { about = feeds.About, entries = List(feeds.Entry) }

return function(options)
	--: is(options, Options)
	local tools, count = options.tools, 0

	local function run(arguments, hear, told)
		--: is(arguments, List(yt_dlp.OfYtDlp))
		--: is(hear, Function({ String }, {}))
		--: is(told, results.Told(results.Nothing))
		local said, is_stopped = "", false
		local list = { yt_dlp.itself.ignore_config(), yt_dlp.itself.no_cache_dir(), yt_dlp.itself.no_warnings() }
		--: is(list, List(yt_dlp.OfYtDlp))
		for _, one in ipairs(arguments) do list[#list + 1] = one end
		local started, why = options.program:run(yt_dlp.itself.call(list), { directory = options.place, environment = options.environment }, { output = hear, said = function(bytes)
			said = (said .. bytes):sub(-2000)
		end, ended = function(ending)
			if is_stopped then return told({ is = "stopped" }) end
			if ending.code == 0 then return told(results.nothing) end
			local problem = said:match("ERROR: ([^\n]*)") or said
			-- What it says of a network that isn't there, a site that is busy or doesn't answer.
			if problem:find("HTTP Error 5%d%d") or problem:find("HTTP Error 429") or problem:find("Unable to download") and (problem:find("refused") or problem:find("timed out") or problem:find("resolve")) then return told({ is = "not now", why = problem }) end
			told(results.failed(problem))
		end })
		if not started then return results.later(tools, told, results.failed(why or "")) end
		return { stop = function()
			is_stopped = true
			started:stop()
		end }
	end
	--: is_function(run, { List(yt_dlp.OfYtDlp), Function({ String }, {}), results.Told(results.Nothing) }, { Running })
	local function ask(arguments, told)
		--: is(arguments, List(yt_dlp.OfYtDlp))
		--: is(told, results.Told(schema.Fields))
		local output = {}
		--: is(output, List(String))
		return run(arguments, function(bytes) output[#output + 1] = bytes end, function(result)
			if result.is ~= "done" then return told(result) end
			local value = attempt(function() return json.read(table.concat(output)) end)
			local fields = value ~= nil and schema.fields(value) or nil
			if fields then told(results.done(fields)) else told(results.failed("yt-dlp said nothing that can be understood")) end
		end)
	end
	--: is_function(ask, { List(yt_dlp.OfYtDlp), results.Told(schema.Fields) }, { Running })

	local function save(address, format, ending, place, told)
		--: is(address, String)
		--: is(format, String)
		--: is(ending, String)
		--: is(place, folders.NewPlace)
		--: is(told, results.Told(folders.PlacedFile))
		local steps, line = results.steps_with_progress(), ""
		count = count + 1
		local name = ("%d.%s"):format(count, ending)
		steps.now(run({ yt_dlp.itself.format(format), yt_dlp.itself.no_part(), yt_dlp.itself.newline(), yt_dlp.itself.progress_template("download:%(progress.downloaded_bytes)s of %(progress.total_bytes)s"), yt_dlp.itself.output(name),
			yt_dlp.itself.text(address) }, function(bytes)
			line = line .. bytes
			for one in line:gmatch("([^\n]*)\n") do
				local done, total = one:match("^(%d+) of (%w+)")
				if done then steps.tell_progress({ done = tonumber(done) or 0, total = tonumber(total or ""), unit = "bytes" }) end
			end
			line = line:match("[^\n]*$") or ""
		end, function(result)
			local function clean(outcome)
				--: is(outcome, results.Result(folders.PlacedFile))
				steps.now(results.list_all(options.folder.list, function(listed)
					--: is(listed, results.Result(List(folders.Entry)))
					if listed.is ~= "done" then return told(outcome) end
					for _, one in ipairs(listed.value) do 						if one.is == "file" and one.name == name then
							local remove = one.remove
							if remove then return remove(function() told(outcome) end) end
						else continue end
					end
					told(outcome)
				end))
			end
			--: is_function(clean, { results.Result(folders.PlacedFile) }, {})
			if result.is ~= "done" then return clean(result) end
			steps.now(folders.find(options.folder, name, function(found)
				if found.is ~= "done" then return told(found) end
				local file = found.value
				if file.is ~= "file" then return told(results.failed("yt-dlp wrote no file")) end
				steps.now(folders.add_copy(file.file, place, function(copied) if copied.is == "done" then clean(results.done(copied.value.value)) else clean(copied) end end))
			end))
		end))
		return steps.running
	end
	--: is_function(save, { String, String, String, folders.NewPlace, results.Told(folders.PlacedFile) }, { Running })

	-- item: which one of those at the address, if there are several and it has no address of its own.
	local function media_of(address, item, told)
		--: is(address, String)
		--: is(told, results.Told(List(feeds.Medium)))
		local arguments = { yt_dlp.itself.dump_single_json() }
		--: is(arguments, List(yt_dlp.OfYtDlp))
		if item then arguments[2] = yt_dlp.itself.playlist_items(("%d"):format(item)) end
		arguments[#arguments + 1] = yt_dlp.itself.text(address)
		return ask(arguments, function(result)
			if result.is ~= "done" then return told(result) end
			local own = schema.fields((schema.items(result.value.entries) or {})[1]) or result.value
			local media = {}
			--: is(media, List(feeds.Medium))
			local formats = schema.items(own.formats) or {}
			for i = #formats, 1, -1 do
				local one = schema.fields(formats[i] or false)
				local id = one and schema.text(one.format_id)
				if not one or not id then continue end
				local ending = schema.text(one.ext) or "bin"
				-- Without what it's made of it can't be told; these are what sites have for hearing alone.
				local is_sound = one.vcodec == "none" and one.acodec ~= "none" or ending == "mp3" or ending == "m4a" or ending == "ogg" or ending == "opus" or ending == "flac"
				local is_picture = one.vcodec == "none" and one.acodec == "none"
				media[#media + 1] = { is = is_picture and "other" or is_sound and "sound" or "film", label = schema.text(one.format_note) or schema.text(one.format) or id, content_type = (is_sound and "audio/" or "video/") .. ending,
					size_bytes = schema.number(one.filesize) or schema.number(one.filesize_approx), seconds = schema.number(own.duration), height_pixels = schema.number(one.height),
					save = function(place, told_it) return save(schema.text(own.webpage_url) or address, id, ending:gsub("%W", ""), place, told_it) end }
			end
			told(results.done(media))
		end)
	end
	--: is_function(media_of, { String, Optional(Number), results.Told(List(feeds.Medium)) }, { Running })

	local function read(told)
		--: is(told, results.Told(Read))
		return ask({ yt_dlp.itself.dump_single_json(), yt_dlp.itself.flat_playlist(), yt_dlp.itself.text(options.address) }, function(result)
			if result.is ~= "done" then return told(result) end
			local all = result.value
			local made = { about = { title = schema.text(all.title) or "", text = schema.text(all.description) or "", page_address = schema.text(all.webpage_url) or options.address }, entries = {} } --: is(made, Read)
			local alone = { is = "object", fields = all } --: is(alone, Json)
			local distinct = keys.new()
			for i, one in ipairs(schema.items(all.entries) or { alone }) do
				local own = schema.fields(one)
				if not own then continue end
				local page = schema.text(own.webpage_url) or schema.text(own.url) or ""
				local id = schema.text(own.id) or page
				local tags, authors = {}, {}
				--: is(tags, List(String)); is(authors, List(String))
				for _, tag in ipairs(schema.items(own.tags) or {}) do tags[#tags + 1] = schema.text(tag) end
				authors[1] = schema.text(own.uploader) or schema.text(own.channel)
				local item = page == "" and i or nil
				local entry = { key = distinct(page ~= "" and page or id), title = schema.text(own.title) or "", text = schema.text(own.description) or "", page_address = page, authors = authors, tags = tags, published_at_unix_seconds = schema.number(own.timestamp),
					list_media = function(told_it) return media_of(item and options.address or page, item, told_it) end } --: is(entry, feeds.Entry)
				made.entries[#made.entries + 1] = entry
			end
			told(results.done(made))
		end)
	end
	--: is_function(read, { results.Told(Read) }, { Running })
	local function entries(told)
		return read(function(result) if result.is == "done" then told(results.done(result.value.entries)) else told(result) end end)
	end
	--: is_function(entries, { results.Told(List(feeds.Entry)) }, { Running })
	return { read_about = function(told)
		return read(function(result) if result.is == "done" then told(results.done(result.value.about)) else told(result) end end)
	end, list_entries = function(told)
		return read(function(result) if result.is == "done" then told(results.part(result.value.entries, nil)) else told(result) end end)
	end, find_one = function(key, told) return feeds.find_one(entries, key, told) end, follow_new_entries = function(follower) return feeds.following(tools, entries, options.every_ms, follower) end }
end
