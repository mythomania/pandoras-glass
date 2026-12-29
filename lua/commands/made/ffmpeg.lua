-- Made by lua/commands/from_manuals/typed.lua from ffmpeg.1. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfFfmpeg = { is = "ffmpeg", words = List(String), places = List(Place) }
--: extends(OfFfmpeg, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "ffmpeg", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFfmpeg })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("ffmpeg", {  }, list)
	 end
	--: is_function(command.call, { List(OfFfmpeg) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFfmpeg })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFfmpeg })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFfmpeg })
	function command.filter_complex(value) return made({ "-filter_complex", words.text(value) }, {  }) end
	--: is_function(command.filter_complex, { String }, { OfFfmpeg })
	function command.license() return made({ "-license" }, {}) end
	--: is_function(command.license, {  }, { OfFfmpeg })
	function command.help(value) if value then return made({ "-help", words.text(value) }, {  }) end return made({ "-help" }, {}) end
	--: is_function(command.help, { Optional(String) }, { OfFfmpeg })
	function command.help_(value) if value then return made({ "--help", words.text(value) }, {  }) end return made({ "--help" }, {}) end
	--: is_function(command.help_, { Optional(String) }, { OfFfmpeg })
	function command.version() return made({ "-version" }, {}) end
	--: is_function(command.version, {  }, { OfFfmpeg })
	function command.buildconf() return made({ "-buildconf" }, {}) end
	--: is_function(command.buildconf, {  }, { OfFfmpeg })
	function command.formats() return made({ "-formats" }, {}) end
	--: is_function(command.formats, {  }, { OfFfmpeg })
	function command.demuxers() return made({ "-demuxers" }, {}) end
	--: is_function(command.demuxers, {  }, { OfFfmpeg })
	function command.muxers() return made({ "-muxers" }, {}) end
	--: is_function(command.muxers, {  }, { OfFfmpeg })
	function command.devices() return made({ "-devices" }, {}) end
	--: is_function(command.devices, {  }, { OfFfmpeg })
	function command.codecs() return made({ "-codecs" }, {}) end
	--: is_function(command.codecs, {  }, { OfFfmpeg })
	function command.decoders() return made({ "-decoders" }, {}) end
	--: is_function(command.decoders, {  }, { OfFfmpeg })
	function command.encoders() return made({ "-encoders" }, {}) end
	--: is_function(command.encoders, {  }, { OfFfmpeg })
	function command.bsfs() return made({ "-bsfs" }, {}) end
	--: is_function(command.bsfs, {  }, { OfFfmpeg })
	function command.protocols() return made({ "-protocols" }, {}) end
	--: is_function(command.protocols, {  }, { OfFfmpeg })
	function command.filters() return made({ "-filters" }, {}) end
	--: is_function(command.filters, {  }, { OfFfmpeg })
	function command.pix_fmts() return made({ "-pix_fmts" }, {}) end
	--: is_function(command.pix_fmts, {  }, { OfFfmpeg })
	function command.sample_fmts() return made({ "-sample_fmts" }, {}) end
	--: is_function(command.sample_fmts, {  }, { OfFfmpeg })
	function command.layouts() return made({ "-layouts" }, {}) end
	--: is_function(command.layouts, {  }, { OfFfmpeg })
	function command.dispositions() return made({ "-dispositions" }, {}) end
	--: is_function(command.dispositions, {  }, { OfFfmpeg })
	function command.colors() return made({ "-colors" }, {}) end
	--: is_function(command.colors, {  }, { OfFfmpeg })
	function command.sources(value) return made({ "-sources", words.text(value) }, {  }) end
	--: is_function(command.sources, { String }, { OfFfmpeg })
	function command.sinks(value) return made({ "-sinks", words.text(value) }, {  }) end
	--: is_function(command.sinks, { String }, { OfFfmpeg })
	function command.loglevel(value) return made({ "-loglevel", words.text(value) }, {  }) end
	--: is_function(command.loglevel, { String }, { OfFfmpeg })
	function command.report() return made({ "-report" }, {}) end
	--: is_function(command.report, {  }, { OfFfmpeg })
	function command.hide_banner() return made({ "-hide_banner" }, {}) end
	--: is_function(command.hide_banner, {  }, { OfFfmpeg })
	function command.cpuflags(value) return made({ "-cpuflags", words.text(value) }, {  }) end
	--: is_function(command.cpuflags, { String }, { OfFfmpeg })
	function command.cpucount(value) return made({ "-cpucount", words.number(value) }, {  }) end
	--: is_function(command.cpucount, { Number }, { OfFfmpeg })
	function command.max_alloc(value) return made({ "-max_alloc", words.text(value) }, {  }) end
	--: is_function(command.max_alloc, { String }, { OfFfmpeg })
	function command.f(value) return made({ "-f", words.text(value) }, {  }) end
	--: is_function(command.f, { String }, { OfFfmpeg })
	function command.i(value) return made({ "-i", words.text(value) }, {  }) end
	--: is_function(command.i, { String }, { OfFfmpeg })
	function command.y() return made({ "-y" }, {}) end
	--: is_function(command.y, {  }, { OfFfmpeg })
	function command.n() return made({ "-n" }, {}) end
	--: is_function(command.n, {  }, { OfFfmpeg })
	function command.stream_loop(value) return made({ "-stream_loop", words.number(value) }, {  }) end
	--: is_function(command.stream_loop, { Number }, { OfFfmpeg })
	function command.recast_media() return made({ "-recast_media" }, {}) end
	--: is_function(command.recast_media, {  }, { OfFfmpeg })
	function command.c(value, of) return made({ "-c" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.c, { String, Optional(String) }, { OfFfmpeg })
	function command.codec(value, of) return made({ "-codec" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.codec, { String, Optional(String) }, { OfFfmpeg })
	function command.t(value) return made({ "-t", words.text(value) }, {  }) end
	--: is_function(command.t, { String }, { OfFfmpeg })
	function command.to(value) return made({ "-to", words.text(value) }, {  }) end
	--: is_function(command.to, { String }, { OfFfmpeg })
	function command.fs(value) return made({ "-fs", words.text(value) }, {  }) end
	--: is_function(command.fs, { String }, { OfFfmpeg })
	function command.ss(value) return made({ "-ss", words.text(value) }, {  }) end
	--: is_function(command.ss, { String }, { OfFfmpeg })
	function command.sseof(value) return made({ "-sseof", words.text(value) }, {  }) end
	--: is_function(command.sseof, { String }, { OfFfmpeg })
	function command.isync(value) return made({ "-isync", words.text(value) }, {  }) end
	--: is_function(command.isync, { String }, { OfFfmpeg })
	function command.itsoffset(value) return made({ "-itsoffset", words.text(value) }, {  }) end
	--: is_function(command.itsoffset, { String }, { OfFfmpeg })
	function command.itsscale(value) return made({ "-itsscale", words.text(value) }, {  }) end
	--: is_function(command.itsscale, { String }, { OfFfmpeg })
	function command.timestamp(value) return made({ "-timestamp", words.text(value) }, {  }) end
	--: is_function(command.timestamp, { String }, { OfFfmpeg })
	function command.metadata(value, of) return made({ "-metadata" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.metadata, { String, Optional(String) }, { OfFfmpeg })
	function command.disposition(value, of) return made({ "-disposition" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.disposition, { String, Optional(String) }, { OfFfmpeg })
	function command.program(value) return made({ "-program", words.text(value) }, {  }) end
	--: is_function(command.program, { String }, { OfFfmpeg })
	function command.stream_group(value) return made({ "-stream_group", words.text(value) }, {  }) end
	--: is_function(command.stream_group, { String }, { OfFfmpeg })
	function command.target(value) return made({ "-target", words.text(value) }, {  }) end
	--: is_function(command.target, { String }, { OfFfmpeg })
	function command.dn() return made({ "-dn" }, {}) end
	--: is_function(command.dn, {  }, { OfFfmpeg })
	function command.dframes(value) return made({ "-dframes", words.number(value) }, {  }) end
	--: is_function(command.dframes, { Number }, { OfFfmpeg })
	function command.frames(value, of) return made({ "-frames" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.frames, { String, Optional(String) }, { OfFfmpeg })
	function command.q(value, of) return made({ "-q" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.q, { String, Optional(String) }, { OfFfmpeg })
	function command.qscale(value, of) return made({ "-qscale" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.qscale, { String, Optional(String) }, { OfFfmpeg })
	function command.filter(value, of) return made({ "-filter" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.filter, { String, Optional(String) }, { OfFfmpeg })
	function command.reinit_filter(value, of) return made({ "-reinit_filter" .. (of and ":" .. words.text(of) or ""), words.number(value) }, {  }) end
	--: is_function(command.reinit_filter, { Number, Optional(String) }, { OfFfmpeg })
	function command.drop_changed(value, of) return made({ "-drop_changed" .. (of and ":" .. words.text(of) or ""), words.number(value) }, {  }) end
	--: is_function(command.drop_changed, { Number, Optional(String) }, { OfFfmpeg })
	function command.filter_threads(value) return made({ "-filter_threads", words.text(value) }, {  }) end
	--: is_function(command.filter_threads, { String }, { OfFfmpeg })
	function command.filter_buffered_frames(value) return made({ "-filter_buffered_frames", words.text(value) }, {  }) end
	--: is_function(command.filter_buffered_frames, { String }, { OfFfmpeg })
	function command.pre(value, of) return made({ "-pre" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.pre, { String, Optional(String) }, { OfFfmpeg })
	function command.stats() return made({ "-stats" }, {}) end
	--: is_function(command.stats, {  }, { OfFfmpeg })
	function command.stats_period(value) return made({ "-stats_period", words.text(value) }, {  }) end
	--: is_function(command.stats_period, { String }, { OfFfmpeg })
	function command.print_graphs() return made({ "-print_graphs" }, {}) end
	--: is_function(command.print_graphs, {  }, { OfFfmpeg })
	function command.print_graphs_file(value) return made({ "-print_graphs_file", value.path }, { value }) end
	--: is_function(command.print_graphs_file, { Place }, { OfFfmpeg })
	function command.print_graphs_format(value) return made({ "-print_graphs_format", words.text(value) }, {  }) end
	--: is_function(command.print_graphs_format, { String }, { OfFfmpeg })
	function command.progress(value) return made({ "-progress", words.text(value) }, {  }) end
	--: is_function(command.progress, { String }, { OfFfmpeg })
	function command.stdin() return made({ "-stdin" }, {}) end
	--: is_function(command.stdin, {  }, { OfFfmpeg })
	function command.debug_ts() return made({ "-debug_ts" }, {}) end
	--: is_function(command.debug_ts, {  }, { OfFfmpeg })
	function command.attach(value) return made({ "-attach", value.path }, { value }) end
	--: is_function(command.attach, { Place }, { OfFfmpeg })
	function command.dump_attachment(value, of) return made({ "-dump_attachment" .. (of and ":" .. words.text(of) or ""), value.path }, { value }) end
	--: is_function(command.dump_attachment, { Place, Optional(String) }, { OfFfmpeg })
	function command.vframes(value) return made({ "-vframes", words.number(value) }, {  }) end
	--: is_function(command.vframes, { Number }, { OfFfmpeg })
	function command.r(value, of) return made({ "-r" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.r, { String, Optional(String) }, { OfFfmpeg })
	function command.fpsmax(value, of) return made({ "-fpsmax" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.fpsmax, { String, Optional(String) }, { OfFfmpeg })
	function command.s(value, of) return made({ "-s" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.s, { String, Optional(String) }, { OfFfmpeg })
	function command.aspect(value, of) return made({ "-aspect" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.aspect, { String, Optional(String) }, { OfFfmpeg })
	function command.display_rotation(value, of) return made({ "-display_rotation" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.display_rotation, { String, Optional(String) }, { OfFfmpeg })
	function command.display_hflip(of) return made({ "-display_hflip" .. (of and ":" .. words.text(of) or "") }, {}) end
	--: is_function(command.display_hflip, { Optional(String) }, { OfFfmpeg })
	function command.display_vflip(of) return made({ "-display_vflip" .. (of and ":" .. words.text(of) or "") }, {}) end
	--: is_function(command.display_vflip, { Optional(String) }, { OfFfmpeg })
	function command.mastering_display(value, of) return made({ "-mastering_display" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.mastering_display, { String, Optional(String) }, { OfFfmpeg })
	function command.content_light(value, of) return made({ "-content_light" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.content_light, { String, Optional(String) }, { OfFfmpeg })
	function command.vn() return made({ "-vn" }, {}) end
	--: is_function(command.vn, {  }, { OfFfmpeg })
	function command.vcodec(value) return made({ "-vcodec", words.text(value) }, {  }) end
	--: is_function(command.vcodec, { String }, { OfFfmpeg })
	function command.pass(value, of) return made({ "-pass" .. (of and ":" .. words.text(of) or ""), words.number(value) }, {  }) end
	--: is_function(command.pass, { Number, Optional(String) }, { OfFfmpeg })
	function command.passlogfile(value, of) return made({ "-passlogfile" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.passlogfile, { String, Optional(String) }, { OfFfmpeg })
	function command.vf(value) return made({ "-vf", words.text(value) }, {  }) end
	--: is_function(command.vf, { String }, { OfFfmpeg })
	function command.autorotate() return made({ "-autorotate" }, {}) end
	--: is_function(command.autorotate, {  }, { OfFfmpeg })
	function command.autoscale() return made({ "-autoscale" }, {}) end
	--: is_function(command.autoscale, {  }, { OfFfmpeg })
	function command.pix_fmt(value, of) return made({ "-pix_fmt" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.pix_fmt, { String, Optional(String) }, { OfFfmpeg })
	function command.sws_flags(value) return made({ "-sws_flags", words.text(value) }, {  }) end
	--: is_function(command.sws_flags, { String }, { OfFfmpeg })
	function command.rc_override(value, of) return made({ "-rc_override" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.rc_override, { String, Optional(String) }, { OfFfmpeg })
	function command.vstats() return made({ "-vstats" }, {}) end
	--: is_function(command.vstats, {  }, { OfFfmpeg })
	function command.vstats_file(value) return made({ "-vstats_file", value.path }, { value }) end
	--: is_function(command.vstats_file, { Place }, { OfFfmpeg })
	function command.vstats_version(value) return made({ "-vstats_version", value.path }, { value }) end
	--: is_function(command.vstats_version, { Place }, { OfFfmpeg })
	function command.vtag(value) return made({ "-vtag", words.text(value) }, {  }) end
	--: is_function(command.vtag, { String }, { OfFfmpeg })
	function command.force_key_frames(value, of) return made({ "-force_key_frames" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.force_key_frames, { String, Optional(String) }, { OfFfmpeg })
	function command.force_key_frames_(value, of) return made({ "-force_key_frames" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.force_key_frames_, { String, Optional(String) }, { OfFfmpeg })
	function command.force_key_frames__(value, of) return made({ "-force_key_frames" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.force_key_frames__, { String, Optional(String) }, { OfFfmpeg })
	function command.force_key_frames___(value, of) return made({ "-force_key_frames" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.force_key_frames___, { String, Optional(String) }, { OfFfmpeg })
	function command.apply_cropping(value, of) return made({ "-apply_cropping" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.apply_cropping, { String, Optional(String) }, { OfFfmpeg })
	function command.copyinkf(of) return made({ "-copyinkf" .. (of and ":" .. words.text(of) or "") }, {}) end
	--: is_function(command.copyinkf, { Optional(String) }, { OfFfmpeg })
	function command.init_hw_device(value) return made({ "-init_hw_device", words.text(value) }, {  }) end
	--: is_function(command.init_hw_device, { String }, { OfFfmpeg })
	function command.filter_hw_device(value) return made({ "-filter_hw_device", words.text(value) }, {  }) end
	--: is_function(command.filter_hw_device, { String }, { OfFfmpeg })
	function command.hwaccel(value, of) return made({ "-hwaccel" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.hwaccel, { String, Optional(String) }, { OfFfmpeg })
	function command.hwaccel_device(value, of) return made({ "-hwaccel_device" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.hwaccel_device, { String, Optional(String) }, { OfFfmpeg })
	function command.hwaccels() return made({ "-hwaccels" }, {}) end
	--: is_function(command.hwaccels, {  }, { OfFfmpeg })
	function command.fix_sub_duration_heartbeat(of) return made({ "-fix_sub_duration_heartbeat" .. (of and ":" .. words.text(of) or "") }, {}) end
	--: is_function(command.fix_sub_duration_heartbeat, { Optional(String) }, { OfFfmpeg })
	function command.aframes(value) return made({ "-aframes", words.number(value) }, {  }) end
	--: is_function(command.aframes, { Number }, { OfFfmpeg })
	function command.ar(value, of) return made({ "-ar" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.ar, { String, Optional(String) }, { OfFfmpeg })
	function command.aq(value) return made({ "-aq", words.text(value) }, {  }) end
	--: is_function(command.aq, { String }, { OfFfmpeg })
	function command.ac(value, of) return made({ "-ac" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.ac, { String, Optional(String) }, { OfFfmpeg })
	function command.an() return made({ "-an" }, {}) end
	--: is_function(command.an, {  }, { OfFfmpeg })
	function command.acodec(value) return made({ "-acodec", words.text(value) }, {  }) end
	--: is_function(command.acodec, { String }, { OfFfmpeg })
	function command.sample_fmt(value, of) return made({ "-sample_fmt" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.sample_fmt, { String, Optional(String) }, { OfFfmpeg })
	function command.af(value) return made({ "-af", words.text(value) }, {  }) end
	--: is_function(command.af, { String }, { OfFfmpeg })
	function command.atag(value) return made({ "-atag", words.text(value) }, {  }) end
	--: is_function(command.atag, { String }, { OfFfmpeg })
	function command.ch_layout(value, of) return made({ "-ch_layout" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.ch_layout, { String, Optional(String) }, { OfFfmpeg })
	function command.channel_layout(value, of) return made({ "-channel_layout" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.channel_layout, { String, Optional(String) }, { OfFfmpeg })
	function command.guess_layout_max(value) return made({ "-guess_layout_max", words.text(value) }, {  }) end
	--: is_function(command.guess_layout_max, { String }, { OfFfmpeg })
	function command.scodec(value) return made({ "-scodec", words.text(value) }, {  }) end
	--: is_function(command.scodec, { String }, { OfFfmpeg })
	function command.sn() return made({ "-sn" }, {}) end
	--: is_function(command.sn, {  }, { OfFfmpeg })
	function command.fix_sub_duration() return made({ "-fix_sub_duration" }, {}) end
	--: is_function(command.fix_sub_duration, {  }, { OfFfmpeg })
	function command.canvas_size(value) return made({ "-canvas_size", words.text(value) }, {  }) end
	--: is_function(command.canvas_size, { String }, { OfFfmpeg })
	function command.map(value) return made({ "-map", words.text(value) }, {  }) end
	--: is_function(command.map, { String }, { OfFfmpeg })
	function command.ignore_unknown() return made({ "-ignore_unknown" }, {}) end
	--: is_function(command.ignore_unknown, {  }, { OfFfmpeg })
	function command.copy_unknown() return made({ "-copy_unknown" }, {}) end
	--: is_function(command.copy_unknown, {  }, { OfFfmpeg })
	function command.map_metadata(value, of) return made({ "-map_metadata" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.map_metadata, { String, Optional(String) }, { OfFfmpeg })
	function command.map_chapters(value) return made({ "-map_chapters", words.text(value) }, {  }) end
	--: is_function(command.map_chapters, { String }, { OfFfmpeg })
	function command.benchmark() return made({ "-benchmark" }, {}) end
	--: is_function(command.benchmark, {  }, { OfFfmpeg })
	function command.benchmark_all() return made({ "-benchmark_all" }, {}) end
	--: is_function(command.benchmark_all, {  }, { OfFfmpeg })
	function command.timelimit(value) return made({ "-timelimit", words.text(value) }, {  }) end
	--: is_function(command.timelimit, { String }, { OfFfmpeg })
	function command.dump() return made({ "-dump" }, {}) end
	--: is_function(command.dump, {  }, { OfFfmpeg })
	function command.hex() return made({ "-hex" }, {}) end
	--: is_function(command.hex, {  }, { OfFfmpeg })
	function command.readrate(value) return made({ "-readrate", words.text(value) }, {  }) end
	--: is_function(command.readrate, { String }, { OfFfmpeg })
	function command.re() return made({ "-re" }, {}) end
	--: is_function(command.re, {  }, { OfFfmpeg })
	function command.readrate_initial_burst(value) return made({ "-readrate_initial_burst", words.text(value) }, {  }) end
	--: is_function(command.readrate_initial_burst, { String }, { OfFfmpeg })
	function command.readrate_catchup(value) return made({ "-readrate_catchup", words.text(value) }, {  }) end
	--: is_function(command.readrate_catchup, { String }, { OfFfmpeg })
	function command.fps_mode(value, of) return made({ "-fps_mode" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.fps_mode, { String, Optional(String) }, { OfFfmpeg })
	function command.frame_drop_threshold(value) return made({ "-frame_drop_threshold", words.text(value) }, {  }) end
	--: is_function(command.frame_drop_threshold, { String }, { OfFfmpeg })
	function command.apad(value) return made({ "-apad", words.text(value) }, {  }) end
	--: is_function(command.apad, { String }, { OfFfmpeg })
	function command.copyts() return made({ "-copyts" }, {}) end
	--: is_function(command.copyts, {  }, { OfFfmpeg })
	function command.start_at_zero() return made({ "-start_at_zero" }, {}) end
	--: is_function(command.start_at_zero, {  }, { OfFfmpeg })
	function command.copytb(value) return made({ "-copytb", words.text(value) }, {  }) end
	--: is_function(command.copytb, { String }, { OfFfmpeg })
	function command._1() return made({ "-1" }, {}) end
	--: is_function(command._1, {  }, { OfFfmpeg })
	function command.enc_time_base(value, of) return made({ "-enc_time_base" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.enc_time_base, { String, Optional(String) }, { OfFfmpeg })
	function command.bitexact() return made({ "-bitexact" }, {}) end
	--: is_function(command.bitexact, {  }, { OfFfmpeg })
	function command.shortest() return made({ "-shortest" }, {}) end
	--: is_function(command.shortest, {  }, { OfFfmpeg })
	function command.shortest_buf_duration(value) return made({ "-shortest_buf_duration", words.text(value) }, {  }) end
	--: is_function(command.shortest_buf_duration, { String }, { OfFfmpeg })
	function command.dts_delta_threshold(value) return made({ "-dts_delta_threshold", words.text(value) }, {  }) end
	--: is_function(command.dts_delta_threshold, { String }, { OfFfmpeg })
	function command.dts_error_threshold(value) return made({ "-dts_error_threshold", words.text(value) }, {  }) end
	--: is_function(command.dts_error_threshold, { String }, { OfFfmpeg })
	function command.muxdelay(value) return made({ "-muxdelay", words.text(value) }, {  }) end
	--: is_function(command.muxdelay, { String }, { OfFfmpeg })
	function command.muxpreload(value) return made({ "-muxpreload", words.text(value) }, {  }) end
	--: is_function(command.muxpreload, { String }, { OfFfmpeg })
	function command.streamid(value) return made({ "-streamid", words.text(value) }, {  }) end
	--: is_function(command.streamid, { String }, { OfFfmpeg })
	function command.bsf(value, of) return made({ "-bsf" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.bsf, { String, Optional(String) }, { OfFfmpeg })
	function command.tag(value, of) return made({ "-tag" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.tag, { String, Optional(String) }, { OfFfmpeg })
	function command.timecode(value) return made({ "-timecode", words.text(value) }, {  }) end
	--: is_function(command.timecode, { String }, { OfFfmpeg })
	function command.map_(value) return made({ "-map", words.text(value) }, {  }) end
	--: is_function(command.map_, { String }, { OfFfmpeg })
	function command.c_v() return made({ "-c:v" }, {}) end
	--: is_function(command.c_v, {  }, { OfFfmpeg })
	function command.sn_() return made({ "-sn" }, {}) end
	--: is_function(command.sn_, {  }, { OfFfmpeg })
	function command.map__() return made({ "-map" }, {}) end
	--: is_function(command.map__, {  }, { OfFfmpeg })
	function command.filter_complex_threads(value) return made({ "-filter_complex_threads", words.text(value) }, {  }) end
	--: is_function(command.filter_complex_threads, { String }, { OfFfmpeg })
	function command.lavfi(value) return made({ "-lavfi", words.text(value) }, {  }) end
	--: is_function(command.lavfi, { String }, { OfFfmpeg })
	function command.accurate_seek() return made({ "-accurate_seek" }, {}) end
	--: is_function(command.accurate_seek, {  }, { OfFfmpeg })
	function command.seek_timestamp() return made({ "-seek_timestamp" }, {}) end
	--: is_function(command.seek_timestamp, {  }, { OfFfmpeg })
	function command.thread_queue_size(value) return made({ "-thread_queue_size", words.text(value) }, {  }) end
	--: is_function(command.thread_queue_size, { String }, { OfFfmpeg })
	function command.sdp_file(value) return made({ "-sdp_file", value.path }, { value }) end
	--: is_function(command.sdp_file, { Place }, { OfFfmpeg })
	function command.discard() return made({ "-discard" }, {}) end
	--: is_function(command.discard, {  }, { OfFfmpeg })
	function command.abort_on(value) return made({ "-abort_on", words.text(value) }, {  }) end
	--: is_function(command.abort_on, { String }, { OfFfmpeg })
	function command.max_error_rate() return made({ "-max_error_rate" }, {}) end
	--: is_function(command.max_error_rate, {  }, { OfFfmpeg })
	function command.xerror() return made({ "-xerror" }, {}) end
	--: is_function(command.xerror, {  }, { OfFfmpeg })
	function command.max_muxing_queue_size(value) return made({ "-max_muxing_queue_size", words.text(value) }, {  }) end
	--: is_function(command.max_muxing_queue_size, { String }, { OfFfmpeg })
	function command.muxing_queue_data_threshold(value) return made({ "-muxing_queue_data_threshold", words.text(value) }, {  }) end
	--: is_function(command.muxing_queue_data_threshold, { String }, { OfFfmpeg })
	function command.auto_conversion_filters() return made({ "-auto_conversion_filters" }, {}) end
	--: is_function(command.auto_conversion_filters, {  }, { OfFfmpeg })
	function command.bits_per_raw_sample(value, of) return made({ "-bits_per_raw_sample" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.bits_per_raw_sample, { String, Optional(String) }, { OfFfmpeg })
	function command.stats_enc_pre(value, of) return made({ "-stats_enc_pre" .. (of and ":" .. words.text(of) or ""), value.path }, { value }) end
	--: is_function(command.stats_enc_pre, { Place, Optional(String) }, { OfFfmpeg })
	function command.stats_enc_post(value, of) return made({ "-stats_enc_post" .. (of and ":" .. words.text(of) or ""), value.path }, { value }) end
	--: is_function(command.stats_enc_post, { Place, Optional(String) }, { OfFfmpeg })
	function command.stats_mux_pre(value, of) return made({ "-stats_mux_pre" .. (of and ":" .. words.text(of) or ""), value.path }, { value }) end
	--: is_function(command.stats_mux_pre, { Place, Optional(String) }, { OfFfmpeg })
	function command.stats_enc_pre_fmt(value, of) return made({ "-stats_enc_pre_fmt" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.stats_enc_pre_fmt, { String, Optional(String) }, { OfFfmpeg })
	function command.stats_enc_post_fmt(value, of) return made({ "-stats_enc_post_fmt" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.stats_enc_post_fmt, { String, Optional(String) }, { OfFfmpeg })
	function command.stats_mux_pre_fmt(value, of) return made({ "-stats_mux_pre_fmt" .. (of and ":" .. words.text(of) or ""), words.text(value) }, {  }) end
	--: is_function(command.stats_mux_pre_fmt, { String, Optional(String) }, { OfFfmpeg })
	M.itself = command
end

return M
