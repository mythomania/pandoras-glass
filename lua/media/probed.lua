-- What the program ffprobe tells of a file, as values.
--
--   probed.look(workshop, copy, told) -> a Running: Facts of a file (media.copies). workshop: media.workshop's, with the program `ffprobe`
--   probed.moments(workshop, copy, stream, told): when each packet of that stream is due, in the order of the times (seconds, as in the file)
local ffprobe = require("commands.made.ffprobe")
local copies = require("media.copies")
local films = require("media.films")
local json = require("web.json")
local results = require("results")
local workshops = require("media.workshop")

local M = {}

-- kind: "video", "audio", "subtitle" and others. seconds: nil if the file doesn't say. degrees_counterclockwise: as FFmpeg counts. pixel_shape: how much wider than high.
--: Stream = { index = Number, kind = String, codec = String, seconds = Optional(Number), language = Optional(String), title = Optional(String), width = Number, height = Number, pixel_shape = Number,
--:   degrees_counterclockwise = Number, pictures_per_second = Optional(Number), samples_per_second = Number, channels = Number, is_cover = Boolean, transfer = String, primaries = String, format = String }
-- starts_at_seconds: what the file calls its beginning. chapters: from there on
--: Facts = { streams = List(Stream), starts_at_seconds = Number, seconds = Optional(Number), chapters = List(films.Chapter), about = films.About }

local command = ffprobe.itself

local function fields_of(value)
	--: is(value, Optional(json.Json))
	local none = {} --: is(none, Map(String, json.Json))
	if type(value) == "table" and value.is == "object" then return value.fields end
	return none
end
--: is_function(fields_of, { Optional(json.Json) }, { Map(String, json.Json) })
local function items_of(value)
	--: is(value, Optional(json.Json))
	local none = {} --: is(none, List(json.Json))
	if type(value) == "table" and value.is == "list" then return value.items end
	return none
end
--: is_function(items_of, { Optional(json.Json) }, { List(json.Json) })
local function text_of(value) return type(value) == "string" and value or "" end
--: is_function(text_of, { Optional(json.Json) }, { String })
-- It writes some numbers as texts.
local function number_of(value)
	--: is(value, Optional(json.Json))
	if type(value) == "number" then return value end
	if type(value) == "string" then return tonumber(value) end
	return nil
end
--: is_function(number_of, { Optional(json.Json) }, { Optional(Number) })
-- "24000/1001" and "4:3". "0/0" means that nobody knows.
local function ratio_of(value)
	--: is(value, Optional(json.Json))
	local a, b = text_of(value):match("^(%d+)[/:](%d+)$")
	local over, under = tonumber(a or ""), tonumber(b or "")
	return over and under and over > 0 and under > 0 and over / under or nil
end
--: is_function(ratio_of, { Optional(json.Json) }, { Optional(Number) })
local function tags_of(value)
	--: is(value, Optional(json.Json))
	local tags = {} --: is(tags, Map(String, String))
	for name, tag in pairs(fields_of(value)) do tags[name:lower()] = text_of(tag) end
	return tags
end
--: is_function(tags_of, { Optional(json.Json) }, { Map(String, String) })
local function known(text) return text and text ~= "" and text ~= "und" and text or nil end
--: is_function(known, { Optional(String) }, { Optional(String) })

local function stream_of(value)
	--: is(value, json.Json)
	local fields = fields_of(value)
	local tags, turned = tags_of(fields.tags), 0
	for _, data in ipairs(items_of(fields.side_data_list)) do turned = number_of(fields_of(data).rotation) or turned end
	-- Matroska has it as 00:00:02.002000000 among what is said of a stream.
	local hours, minutes, rest = (tags.duration or ""):match("^(%d+):(%d+):([%d.]+)$")
	local seconds = number_of(fields.duration)
	local h, m, s = tonumber(hours or ""), tonumber(minutes or ""), tonumber(rest or "")
	if not seconds and h and m and s then seconds = h * 3600 + m * 60 + s end
	return { index = number_of(fields.index) or 0, kind = text_of(fields.codec_type), codec = text_of(fields.codec_name), seconds = seconds, language = known(tags.language), title = known(tags.title), width = number_of(fields.width) or 0,
		height = number_of(fields.height) or 0, pixel_shape = ratio_of(fields.sample_aspect_ratio) or 1, degrees_counterclockwise = turned, pictures_per_second = ratio_of(fields.avg_frame_rate), samples_per_second = number_of(fields.sample_rate) or 0,
		channels = number_of(fields.channels) or 0, is_cover = number_of(fields_of(fields.disposition).attached_pic) == 1, transfer = text_of(fields.color_transfer), primaries = text_of(fields.color_primaries), format = text_of(fields.pix_fmt) }
end
--: is_function(stream_of, { json.Json }, { Stream })

local ENTRIES = "format=start_time,duration,format_name:format_tags:stream=index,codec_type,codec_name,width,height,sample_aspect_ratio,sample_rate,channels,duration,avg_frame_rate,color_transfer,color_primaries,pix_fmt:stream_tags"
	.. ":stream_disposition=attached_pic:stream_side_data=rotation:chapter=start_time:chapter_tags"

function M.look(workshop, copy, told)
	--: is(workshop, workshops.Workshop)
	--: is(copy, copies.Copy)
	--: is(told, results.Told(Facts))
	return workshops.ask(workshop, copy.place, command.call({ command.hide_banner(), command.loglevel("error"), command.of("json"), command.show_entries(ENTRIES), command.raw(copy.name) }), function(asked)
		if asked.is ~= "done" then return told(asked) end
		local value, why = json.read(asked.value.output)
		if not value then return told(results.failed("ffprobe can't be understood: " .. (why or ""))) end
		local all = fields_of(value)
		local format = fields_of(all.format)
		local start, streams, chapters = number_of(format.start_time) or 0, {}, {}
		--: is(streams, List(Stream))
		--: is(chapters, List(films.Chapter))
		for i, stream in ipairs(items_of(all.streams)) do streams[i] = stream_of(stream) end
		-- In Ogg, all that is said of the file is said of its first stream.
		local about = tags_of(format.tags)
		if text_of(format.format_name) == "ogg" then
			for name, value in pairs(tags_of(fields_of(items_of(all.streams)[1]).tags)) do about[name] = about[name] or value end
			local first = streams[1]
			if first then first.title = nil end
		end
		for i, chapter in ipairs(items_of(all.chapters)) do
			local fields = fields_of(chapter)
			chapters[i] = { at_seconds = (number_of(fields.start_time) or 0) - start, title = tags_of(fields.tags).title or "" }
		end
		local facts = { streams = streams, starts_at_seconds = start, seconds = number_of(format.duration), chapters = chapters, about = about } --: is(facts, Facts)
		told(results.done(facts))
	end)
end
--: is_function(M.look, { workshops.Workshop, copies.Copy, results.Told(Facts) }, { results.Running })

function M.moments(workshop, copy, stream, told)
	--: is(workshop, workshops.Workshop)
	--: is(copy, copies.Copy)
	--: is(stream, Number)
	--: is(told, results.Told(List(Number)))
	return workshops.ask(workshop, copy.place, command.call({ command.hide_banner(), command.loglevel("error"), command.select_streams(("%d"):format(stream)), command.of("csv=p=0"), command.show_entries("packet=pts_time,dts_time"), command.raw(copy.name) }), function(asked)
		if asked.is ~= "done" then return told(asked) end
		local all = {} --: is(all, List(Number))
		for shown, decoded in asked.value.output:gmatch("([^,\n]*),?([^,\n]*)[^\n]*\n") do
			local at = tonumber(shown) or tonumber(decoded)
			if at then all[#all + 1] = at end
		end
		table.sort(all)
		told(results.done(all))
	end)
end
--: is_function(M.moments, { workshops.Workshop, copies.Copy, Number, results.Told(List(Number)) }, { results.Running })

return M
