-- Reads information about files with ffprobe.
local ffprobe = require("commands.made.ffprobe")
local temporary_copies = require("media.temporary_copies")
local videos = require("media.videos")
local json = require("web.json")
local results = require("results")
local media_tool_sandbox = require("media.media_tool_sandbox")

local M = {}

-- codec_type: "video", "audio", "subtitle" and others.
-- duration_seconds: nil if the file doesn't contain it.
-- pixel_aspect_ratio: the width of a pixel divided by its height.
--: ProbedStream = { index = Number, codec_type = String, codec_name = String, duration_seconds = Optional(Number), language = Optional(String), title = Optional(String), width_px = Number, height_px = Number, pixel_aspect_ratio = Number,
--:   rotation_degrees_counterclockwise = Number, frames_per_second = Optional(Number), samples_per_second = Number, channels = Number, is_cover_image = Boolean, color_transfer = String, color_primaries = String, pixel_format = String }
-- start_seconds: the timestamp at which the file starts. The times of the chapters are relative to it.
--: ProbedFile = { streams = List(ProbedStream), start_seconds = Number, duration_seconds = Optional(Number), chapters = List(videos.VideoChapter), metadata_tags = videos.MetadataTags }

local command = ffprobe.itself

local function get_fields(value)
	--: is(value, Optional(json.Json))
	--: returns(Map(String, json.Json))
	local none = {} --: is(none, Map(String, json.Json))
	if type(value) == "table" and value.discriminator == "object" then return value.fields end
	return none
end
local function get_items(value)
	--: is(value, Optional(json.Json))
	--: returns(List(json.Json))
	local none = {} --: is(none, List(json.Json))
	if type(value) == "table" and value.discriminator == "list" then return value.items end
	return none
end
local function get_text(value)
	--: is(value, Optional(json.Json))
	--: returns(String)
	return type(value) == "string" and value or ""
end
-- ffprobe writes some numbers as strings.
local function get_number(value)
	--: is(value, Optional(json.Json))
	--: returns(Optional(Number))
	if type(value) == "number" then return value end
	if type(value) == "string" then return tonumber(value) end
	return nil
end
-- Parses ratios such as "24000/1001" and "4:3". "0/0" means unknown.
local function get_ratio(value)
	--: is(value, Optional(json.Json))
	--: returns(Optional(Number))
	local numerator_text, denominator_text = get_text(value):match("^(%d+)[/:](%d+)$")
	local numerator, denominator = tonumber(numerator_text or ""), tonumber(denominator_text or "")
	return numerator and denominator and numerator > 0 and denominator > 0 and numerator / denominator or nil
end
local function get_tags(value)
	--: is(value, Optional(json.Json))
	--: returns(Map(String, String))
	local tags = {} --: is(tags, Map(String, String))
	for name, tag in pairs(get_fields(value)) do tags[name:lower()] = get_text(tag) end
	return tags
end
local function get_known_text(text)
	--: is(text, Optional(String))
	--: returns(Optional(String))
	return text and text ~= "" and text ~= "und" and text or nil
end

local function create_probed_stream(value)
	--: is(value, json.Json)
	--: returns(ProbedStream)
	local fields = get_fields(value)
	local tags, rotation_degrees = get_tags(fields.tags), 0
	for _, data in ipairs(get_items(fields.side_data_list)) do rotation_degrees = get_number(get_fields(data).rotation) or rotation_degrees end
	-- Matroska stores the duration as a tag of the stream, such as 00:00:02.002000000.
	local hours_text, minutes_text, seconds_text = (tags.duration or ""):match("^(%d+):(%d+):([%d.]+)$")
	local duration_seconds = get_number(fields.duration)
	local hours, minutes, seconds = tonumber(hours_text or ""), tonumber(minutes_text or ""), tonumber(seconds_text or "")
	if not duration_seconds and hours and minutes and seconds then duration_seconds = hours * 3600 + minutes * 60 + seconds end
	return { index = get_number(fields.index) or 0, codec_type = get_text(fields.codec_type), codec_name = get_text(fields.codec_name), duration_seconds = duration_seconds, language = get_known_text(tags.language), title = get_known_text(tags.title), width_px = get_number(fields.width) or 0,
		height_px = get_number(fields.height) or 0, pixel_aspect_ratio = get_ratio(fields.sample_aspect_ratio) or 1, rotation_degrees_counterclockwise = rotation_degrees, frames_per_second = get_ratio(fields.avg_frame_rate), samples_per_second = get_number(fields.sample_rate) or 0,
		channels = get_number(fields.channels) or 0, is_cover_image = get_number(get_fields(fields.disposition).attached_pic) == 1, color_transfer = get_text(fields.color_transfer), color_primaries = get_text(fields.color_primaries), pixel_format = get_text(fields.pix_fmt) }
end

local ENTRIES = "format=start_time,duration,format_name:format_tags:stream=index,codec_type,codec_name,width,height,sample_aspect_ratio,sample_rate,channels,duration,avg_frame_rate,color_transfer,color_primaries,pix_fmt:stream_tags"
	.. ":stream_disposition=attached_pic:stream_side_data=rotation:chapter=start_time:chapter_tags"

-- tool_sandbox: with the program ffprobe, also in read_packet_times().
function M.probe_file(tool_sandbox, temporary_copy, callback)
	--: is(tool_sandbox, media_tool_sandbox.ToolSandbox)
	--: is(temporary_copy, temporary_copies.TemporaryCopy)
	--: is(callback, results.ResultCallback(ProbedFile))
	--: returns(results.Operation)
	return media_tool_sandbox.run_tool(tool_sandbox, temporary_copy.path_capability, command.call({ command.hide_banner(), command.loglevel("error"), command.of("json"), command.show_entries(ENTRIES), command.raw(temporary_copy.name) }), function(tool_result)
		if tool_result.discriminator ~= "done" then return callback(tool_result) end
		local value, error_message = json.parse(tool_result.value.output)
		if not value then return callback(results.failed("ffprobe can't be understood: " .. (error_message or ""))) end
		local probed_fields = get_fields(value)
		local format = get_fields(probed_fields.format)
		local start_seconds, streams, chapters = get_number(format.start_time) or 0, {}, {}
		--: is(streams, List(ProbedStream))
		--: is(chapters, List(videos.VideoChapter))
		for i, stream in ipairs(get_items(probed_fields.streams)) do streams[i] = create_probed_stream(stream) end
		-- Ogg stores the tags of the file in its first stream.
		local metadata_tags = get_tags(format.tags)
		if get_text(format.format_name) == "ogg" then
			for name, value in pairs(get_tags(get_fields(get_items(probed_fields.streams)[1]).tags)) do metadata_tags[name] = metadata_tags[name] or value end
			local first_stream = streams[1]
			if first_stream then first_stream.title = nil end
		end
		for i, chapter in ipairs(get_items(probed_fields.chapters)) do
			local fields = get_fields(chapter)
			chapters[i] = { start_seconds = (get_number(fields.start_time) or 0) - start_seconds, title = get_tags(fields.tags).title or "" }
		end
		local probed_file = { streams = streams, start_seconds = start_seconds, duration_seconds = get_number(format.duration), chapters = chapters, metadata_tags = metadata_tags } --: is(probed_file, ProbedFile)
		callback(results.success(probed_file))
	end)
end

-- Returns the presentation time of each packet of the stream, sorted, in seconds, not relative to the start of the file.
function M.read_packet_times(tool_sandbox, temporary_copy, stream_index, callback)
	--: is(tool_sandbox, media_tool_sandbox.ToolSandbox)
	--: is(temporary_copy, temporary_copies.TemporaryCopy)
	--: is(stream_index, Number)
	--: is(callback, results.ResultCallback(List(Number)))
	--: returns(results.Operation)
	return media_tool_sandbox.run_tool(tool_sandbox, temporary_copy.path_capability, command.call({ command.hide_banner(), command.loglevel("error"), command.select_streams(("%d"):format(stream_index)), command.of("csv=p=0"), command.show_entries("packet=pts_time,dts_time"), command.raw(temporary_copy.name) }), function(tool_result)
		if tool_result.discriminator ~= "done" then return callback(tool_result) end
		local packet_times = {} --: is(packet_times, List(Number))
		for presentation_time, decoding_time in tool_result.value.output:gmatch("([^,\n]*),?([^,\n]*)[^\n]*\n") do
			local packet_time = tonumber(presentation_time) or tonumber(decoding_time)
			if packet_time then packet_times[#packet_times + 1] = packet_time end
		end
		table.sort(packet_times)
		callback(results.success(packet_times))
	end)
end

return M
