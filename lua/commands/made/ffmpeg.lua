-- Made by lua/commands/from_manuals/write_lua.lua from ffmpeg.1. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfFfmpeg = { is = "ffmpeg", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFfmpeg, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFfmpeg)
		return { is = "ffmpeg", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFfmpeg))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("ffmpeg", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFfmpeg)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ words.checked_text(value) }, {})
	end
	function command.filter_complex(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-filter_complex", words.checked_text(value) }, {  })
	end
	function command.license()
		--: returns(OfFfmpeg)
		return made({ "-license" }, {})
	end
	function command.help(value)
		--: is(value, Optional(String))
		--: returns(OfFfmpeg)
		if value then return made({ "-help", words.checked_text(value) }, {  }) end return made({ "-help" }, {})
	end
	function command.help_(value)
		--: is(value, Optional(String))
		--: returns(OfFfmpeg)
		if value then return made({ "--help", words.checked_text(value) }, {  }) end return made({ "--help" }, {})
	end
	function command.version()
		--: returns(OfFfmpeg)
		return made({ "-version" }, {})
	end
	function command.buildconf()
		--: returns(OfFfmpeg)
		return made({ "-buildconf" }, {})
	end
	function command.formats()
		--: returns(OfFfmpeg)
		return made({ "-formats" }, {})
	end
	function command.demuxers()
		--: returns(OfFfmpeg)
		return made({ "-demuxers" }, {})
	end
	function command.muxers()
		--: returns(OfFfmpeg)
		return made({ "-muxers" }, {})
	end
	function command.devices()
		--: returns(OfFfmpeg)
		return made({ "-devices" }, {})
	end
	function command.codecs()
		--: returns(OfFfmpeg)
		return made({ "-codecs" }, {})
	end
	function command.decoders()
		--: returns(OfFfmpeg)
		return made({ "-decoders" }, {})
	end
	function command.encoders()
		--: returns(OfFfmpeg)
		return made({ "-encoders" }, {})
	end
	function command.bsfs()
		--: returns(OfFfmpeg)
		return made({ "-bsfs" }, {})
	end
	function command.protocols()
		--: returns(OfFfmpeg)
		return made({ "-protocols" }, {})
	end
	function command.filters()
		--: returns(OfFfmpeg)
		return made({ "-filters" }, {})
	end
	function command.pix_fmts()
		--: returns(OfFfmpeg)
		return made({ "-pix_fmts" }, {})
	end
	function command.sample_fmts()
		--: returns(OfFfmpeg)
		return made({ "-sample_fmts" }, {})
	end
	function command.layouts()
		--: returns(OfFfmpeg)
		return made({ "-layouts" }, {})
	end
	function command.dispositions()
		--: returns(OfFfmpeg)
		return made({ "-dispositions" }, {})
	end
	function command.colors()
		--: returns(OfFfmpeg)
		return made({ "-colors" }, {})
	end
	function command.sources(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-sources", words.checked_text(value) }, {  })
	end
	function command.sinks(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-sinks", words.checked_text(value) }, {  })
	end
	function command.loglevel(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-loglevel", words.checked_text(value) }, {  })
	end
	function command.report()
		--: returns(OfFfmpeg)
		return made({ "-report" }, {})
	end
	function command.hide_banner()
		--: returns(OfFfmpeg)
		return made({ "-hide_banner" }, {})
	end
	function command.cpuflags(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-cpuflags", words.checked_text(value) }, {  })
	end
	function command.cpucount(value)
		--: is(value, Number)
		--: returns(OfFfmpeg)
		return made({ "-cpucount", words.text_from_number(value) }, {  })
	end
	function command.max_alloc(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-max_alloc", words.checked_text(value) }, {  })
	end
	function command.f(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-f", words.checked_text(value) }, {  })
	end
	function command.i(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-i", words.checked_text(value) }, {  })
	end
	function command.y()
		--: returns(OfFfmpeg)
		return made({ "-y" }, {})
	end
	function command.n()
		--: returns(OfFfmpeg)
		return made({ "-n" }, {})
	end
	function command.stream_loop(value)
		--: is(value, Number)
		--: returns(OfFfmpeg)
		return made({ "-stream_loop", words.text_from_number(value) }, {  })
	end
	function command.recast_media()
		--: returns(OfFfmpeg)
		return made({ "-recast_media" }, {})
	end
	function command.c(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-c" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.codec(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-codec" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.t(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-t", words.checked_text(value) }, {  })
	end
	function command.to(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-to", words.checked_text(value) }, {  })
	end
	function command.fs(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-fs", words.checked_text(value) }, {  })
	end
	function command.ss(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-ss", words.checked_text(value) }, {  })
	end
	function command.sseof(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-sseof", words.checked_text(value) }, {  })
	end
	function command.isync(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-isync", words.checked_text(value) }, {  })
	end
	function command.itsoffset(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-itsoffset", words.checked_text(value) }, {  })
	end
	function command.itsscale(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-itsscale", words.checked_text(value) }, {  })
	end
	function command.timestamp(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-timestamp", words.checked_text(value) }, {  })
	end
	function command.metadata(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-metadata" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.disposition(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-disposition" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.program(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-program", words.checked_text(value) }, {  })
	end
	function command.stream_group(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-stream_group", words.checked_text(value) }, {  })
	end
	function command.target(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-target", words.checked_text(value) }, {  })
	end
	function command.dn()
		--: returns(OfFfmpeg)
		return made({ "-dn" }, {})
	end
	function command.dframes(value)
		--: is(value, Number)
		--: returns(OfFfmpeg)
		return made({ "-dframes", words.text_from_number(value) }, {  })
	end
	function command.frames(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-frames" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.q(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-q" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.qscale(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-qscale" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.filter(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-filter" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.reinit_filter(value, of)
		--: is(value, Number); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-reinit_filter" .. (of and ":" .. words.checked_text(of) or ""), words.text_from_number(value) }, {  })
	end
	function command.drop_changed(value, of)
		--: is(value, Number); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-drop_changed" .. (of and ":" .. words.checked_text(of) or ""), words.text_from_number(value) }, {  })
	end
	function command.filter_threads(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-filter_threads", words.checked_text(value) }, {  })
	end
	function command.filter_buffered_frames(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-filter_buffered_frames", words.checked_text(value) }, {  })
	end
	function command.pre(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-pre" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.stats()
		--: returns(OfFfmpeg)
		return made({ "-stats" }, {})
	end
	function command.stats_period(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-stats_period", words.checked_text(value) }, {  })
	end
	function command.print_graphs()
		--: returns(OfFfmpeg)
		return made({ "-print_graphs" }, {})
	end
	function command.print_graphs_file(value)
		--: is(value, Place)
		--: returns(OfFfmpeg)
		return made({ "-print_graphs_file", value.path }, { value })
	end
	function command.print_graphs_format(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-print_graphs_format", words.checked_text(value) }, {  })
	end
	function command.progress(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-progress", words.checked_text(value) }, {  })
	end
	function command.stdin()
		--: returns(OfFfmpeg)
		return made({ "-stdin" }, {})
	end
	function command.debug_ts()
		--: returns(OfFfmpeg)
		return made({ "-debug_ts" }, {})
	end
	function command.attach(value)
		--: is(value, Place)
		--: returns(OfFfmpeg)
		return made({ "-attach", value.path }, { value })
	end
	function command.dump_attachment(value, of)
		--: is(value, Place); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-dump_attachment" .. (of and ":" .. words.checked_text(of) or ""), value.path }, { value })
	end
	function command.vframes(value)
		--: is(value, Number)
		--: returns(OfFfmpeg)
		return made({ "-vframes", words.text_from_number(value) }, {  })
	end
	function command.r(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-r" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.fpsmax(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-fpsmax" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.s(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-s" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.aspect(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-aspect" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.display_rotation(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-display_rotation" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.display_hflip(of)
		--: is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-display_hflip" .. (of and ":" .. words.checked_text(of) or "") }, {})
	end
	function command.display_vflip(of)
		--: is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-display_vflip" .. (of and ":" .. words.checked_text(of) or "") }, {})
	end
	function command.mastering_display(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-mastering_display" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.content_light(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-content_light" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.vn()
		--: returns(OfFfmpeg)
		return made({ "-vn" }, {})
	end
	function command.vcodec(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-vcodec", words.checked_text(value) }, {  })
	end
	function command.pass(value, of)
		--: is(value, Number); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-pass" .. (of and ":" .. words.checked_text(of) or ""), words.text_from_number(value) }, {  })
	end
	function command.passlogfile(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-passlogfile" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.vf(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-vf", words.checked_text(value) }, {  })
	end
	function command.autorotate()
		--: returns(OfFfmpeg)
		return made({ "-autorotate" }, {})
	end
	function command.autoscale()
		--: returns(OfFfmpeg)
		return made({ "-autoscale" }, {})
	end
	function command.pix_fmt(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-pix_fmt" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.sws_flags(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-sws_flags", words.checked_text(value) }, {  })
	end
	function command.rc_override(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-rc_override" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.vstats()
		--: returns(OfFfmpeg)
		return made({ "-vstats" }, {})
	end
	function command.vstats_file(value)
		--: is(value, Place)
		--: returns(OfFfmpeg)
		return made({ "-vstats_file", value.path }, { value })
	end
	function command.vstats_version(value)
		--: is(value, Place)
		--: returns(OfFfmpeg)
		return made({ "-vstats_version", value.path }, { value })
	end
	function command.vtag(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-vtag", words.checked_text(value) }, {  })
	end
	function command.force_key_frames(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-force_key_frames" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.force_key_frames_(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-force_key_frames" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.force_key_frames__(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-force_key_frames" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.force_key_frames___(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-force_key_frames" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.apply_cropping(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-apply_cropping" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.copyinkf(of)
		--: is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-copyinkf" .. (of and ":" .. words.checked_text(of) or "") }, {})
	end
	function command.init_hw_device(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-init_hw_device", words.checked_text(value) }, {  })
	end
	function command.filter_hw_device(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-filter_hw_device", words.checked_text(value) }, {  })
	end
	function command.hwaccel(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-hwaccel" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.hwaccel_device(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-hwaccel_device" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.hwaccels()
		--: returns(OfFfmpeg)
		return made({ "-hwaccels" }, {})
	end
	function command.fix_sub_duration_heartbeat(of)
		--: is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-fix_sub_duration_heartbeat" .. (of and ":" .. words.checked_text(of) or "") }, {})
	end
	function command.aframes(value)
		--: is(value, Number)
		--: returns(OfFfmpeg)
		return made({ "-aframes", words.text_from_number(value) }, {  })
	end
	function command.ar(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-ar" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.aq(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-aq", words.checked_text(value) }, {  })
	end
	function command.ac(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-ac" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.an()
		--: returns(OfFfmpeg)
		return made({ "-an" }, {})
	end
	function command.acodec(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-acodec", words.checked_text(value) }, {  })
	end
	function command.sample_fmt(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-sample_fmt" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.af(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-af", words.checked_text(value) }, {  })
	end
	function command.atag(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-atag", words.checked_text(value) }, {  })
	end
	function command.ch_layout(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-ch_layout" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.channel_layout(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-channel_layout" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.guess_layout_max(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-guess_layout_max", words.checked_text(value) }, {  })
	end
	function command.scodec(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-scodec", words.checked_text(value) }, {  })
	end
	function command.sn()
		--: returns(OfFfmpeg)
		return made({ "-sn" }, {})
	end
	function command.fix_sub_duration()
		--: returns(OfFfmpeg)
		return made({ "-fix_sub_duration" }, {})
	end
	function command.canvas_size(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-canvas_size", words.checked_text(value) }, {  })
	end
	function command.map(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-map", words.checked_text(value) }, {  })
	end
	function command.ignore_unknown()
		--: returns(OfFfmpeg)
		return made({ "-ignore_unknown" }, {})
	end
	function command.copy_unknown()
		--: returns(OfFfmpeg)
		return made({ "-copy_unknown" }, {})
	end
	function command.map_metadata(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-map_metadata" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.map_chapters(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-map_chapters", words.checked_text(value) }, {  })
	end
	function command.benchmark()
		--: returns(OfFfmpeg)
		return made({ "-benchmark" }, {})
	end
	function command.benchmark_all()
		--: returns(OfFfmpeg)
		return made({ "-benchmark_all" }, {})
	end
	function command.timelimit(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-timelimit", words.checked_text(value) }, {  })
	end
	function command.dump()
		--: returns(OfFfmpeg)
		return made({ "-dump" }, {})
	end
	function command.hex()
		--: returns(OfFfmpeg)
		return made({ "-hex" }, {})
	end
	function command.readrate(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-readrate", words.checked_text(value) }, {  })
	end
	function command.re()
		--: returns(OfFfmpeg)
		return made({ "-re" }, {})
	end
	function command.readrate_initial_burst(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-readrate_initial_burst", words.checked_text(value) }, {  })
	end
	function command.readrate_catchup(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-readrate_catchup", words.checked_text(value) }, {  })
	end
	function command.fps_mode(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-fps_mode" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.frame_drop_threshold(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-frame_drop_threshold", words.checked_text(value) }, {  })
	end
	function command.apad(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-apad", words.checked_text(value) }, {  })
	end
	function command.copyts()
		--: returns(OfFfmpeg)
		return made({ "-copyts" }, {})
	end
	function command.start_at_zero()
		--: returns(OfFfmpeg)
		return made({ "-start_at_zero" }, {})
	end
	function command.copytb(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-copytb", words.checked_text(value) }, {  })
	end
	function command._1()
		--: returns(OfFfmpeg)
		return made({ "-1" }, {})
	end
	function command.enc_time_base(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-enc_time_base" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.bitexact()
		--: returns(OfFfmpeg)
		return made({ "-bitexact" }, {})
	end
	function command.shortest()
		--: returns(OfFfmpeg)
		return made({ "-shortest" }, {})
	end
	function command.shortest_buf_duration(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-shortest_buf_duration", words.checked_text(value) }, {  })
	end
	function command.dts_delta_threshold(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-dts_delta_threshold", words.checked_text(value) }, {  })
	end
	function command.dts_error_threshold(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-dts_error_threshold", words.checked_text(value) }, {  })
	end
	function command.muxdelay(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-muxdelay", words.checked_text(value) }, {  })
	end
	function command.muxpreload(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-muxpreload", words.checked_text(value) }, {  })
	end
	function command.streamid(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-streamid", words.checked_text(value) }, {  })
	end
	function command.bsf(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-bsf" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.tag(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-tag" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.timecode(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-timecode", words.checked_text(value) }, {  })
	end
	function command.map_(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-map", words.checked_text(value) }, {  })
	end
	function command.c_v()
		--: returns(OfFfmpeg)
		return made({ "-c:v" }, {})
	end
	function command.sn_()
		--: returns(OfFfmpeg)
		return made({ "-sn" }, {})
	end
	function command.map__()
		--: returns(OfFfmpeg)
		return made({ "-map" }, {})
	end
	function command.filter_complex_threads(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-filter_complex_threads", words.checked_text(value) }, {  })
	end
	function command.lavfi(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-lavfi", words.checked_text(value) }, {  })
	end
	function command.accurate_seek()
		--: returns(OfFfmpeg)
		return made({ "-accurate_seek" }, {})
	end
	function command.seek_timestamp()
		--: returns(OfFfmpeg)
		return made({ "-seek_timestamp" }, {})
	end
	function command.thread_queue_size(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-thread_queue_size", words.checked_text(value) }, {  })
	end
	function command.sdp_file(value)
		--: is(value, Place)
		--: returns(OfFfmpeg)
		return made({ "-sdp_file", value.path }, { value })
	end
	function command.discard()
		--: returns(OfFfmpeg)
		return made({ "-discard" }, {})
	end
	function command.abort_on(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-abort_on", words.checked_text(value) }, {  })
	end
	function command.max_error_rate()
		--: returns(OfFfmpeg)
		return made({ "-max_error_rate" }, {})
	end
	function command.xerror()
		--: returns(OfFfmpeg)
		return made({ "-xerror" }, {})
	end
	function command.max_muxing_queue_size(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-max_muxing_queue_size", words.checked_text(value) }, {  })
	end
	function command.muxing_queue_data_threshold(value)
		--: is(value, String)
		--: returns(OfFfmpeg)
		return made({ "-muxing_queue_data_threshold", words.checked_text(value) }, {  })
	end
	function command.auto_conversion_filters()
		--: returns(OfFfmpeg)
		return made({ "-auto_conversion_filters" }, {})
	end
	function command.bits_per_raw_sample(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-bits_per_raw_sample" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.stats_enc_pre(value, of)
		--: is(value, Place); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-stats_enc_pre" .. (of and ":" .. words.checked_text(of) or ""), value.path }, { value })
	end
	function command.stats_enc_post(value, of)
		--: is(value, Place); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-stats_enc_post" .. (of and ":" .. words.checked_text(of) or ""), value.path }, { value })
	end
	function command.stats_mux_pre(value, of)
		--: is(value, Place); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-stats_mux_pre" .. (of and ":" .. words.checked_text(of) or ""), value.path }, { value })
	end
	function command.stats_enc_pre_fmt(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-stats_enc_pre_fmt" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.stats_enc_post_fmt(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-stats_enc_post_fmt" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	function command.stats_mux_pre_fmt(value, of)
		--: is(value, String); is(of, Optional(String))
		--: returns(OfFfmpeg)
		return made({ "-stats_mux_pre_fmt" .. (of and ":" .. words.checked_text(of) or ""), words.checked_text(value) }, {  })
	end
	M.itself = command
end

return M
