-- Made by lua/commands/from_manuals/typed.lua from ffprobe.1. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfFfprobe = { is = "ffprobe", words = List(String), places = List(Place) }
--: extends(OfFfprobe, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "ffprobe", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfFfprobe })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("ffprobe", {  }, list)
	 end
	--: is_function(command.call, { List(OfFfprobe) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfFfprobe })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfFfprobe })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfFfprobe })
	function command.license() return made({ "-license" }, {}) end
	--: is_function(command.license, {  }, { OfFfprobe })
	function command.help(value) if value then return made({ "-help", words.text(value) }, {  }) end return made({ "-help" }, {}) end
	--: is_function(command.help, { Optional(String) }, { OfFfprobe })
	function command.help_(value) if value then return made({ "--help", words.text(value) }, {  }) end return made({ "--help" }, {}) end
	--: is_function(command.help_, { Optional(String) }, { OfFfprobe })
	function command.version() return made({ "-version" }, {}) end
	--: is_function(command.version, {  }, { OfFfprobe })
	function command.buildconf() return made({ "-buildconf" }, {}) end
	--: is_function(command.buildconf, {  }, { OfFfprobe })
	function command.formats() return made({ "-formats" }, {}) end
	--: is_function(command.formats, {  }, { OfFfprobe })
	function command.demuxers() return made({ "-demuxers" }, {}) end
	--: is_function(command.demuxers, {  }, { OfFfprobe })
	function command.muxers() return made({ "-muxers" }, {}) end
	--: is_function(command.muxers, {  }, { OfFfprobe })
	function command.devices() return made({ "-devices" }, {}) end
	--: is_function(command.devices, {  }, { OfFfprobe })
	function command.codecs() return made({ "-codecs" }, {}) end
	--: is_function(command.codecs, {  }, { OfFfprobe })
	function command.decoders() return made({ "-decoders" }, {}) end
	--: is_function(command.decoders, {  }, { OfFfprobe })
	function command.encoders() return made({ "-encoders" }, {}) end
	--: is_function(command.encoders, {  }, { OfFfprobe })
	function command.bsfs() return made({ "-bsfs" }, {}) end
	--: is_function(command.bsfs, {  }, { OfFfprobe })
	function command.protocols() return made({ "-protocols" }, {}) end
	--: is_function(command.protocols, {  }, { OfFfprobe })
	function command.filters() return made({ "-filters" }, {}) end
	--: is_function(command.filters, {  }, { OfFfprobe })
	function command.pix_fmts() return made({ "-pix_fmts" }, {}) end
	--: is_function(command.pix_fmts, {  }, { OfFfprobe })
	function command.sample_fmts() return made({ "-sample_fmts" }, {}) end
	--: is_function(command.sample_fmts, {  }, { OfFfprobe })
	function command.layouts() return made({ "-layouts" }, {}) end
	--: is_function(command.layouts, {  }, { OfFfprobe })
	function command.dispositions() return made({ "-dispositions" }, {}) end
	--: is_function(command.dispositions, {  }, { OfFfprobe })
	function command.colors() return made({ "-colors" }, {}) end
	--: is_function(command.colors, {  }, { OfFfprobe })
	function command.sources(value) return made({ "-sources", words.text(value) }, {  }) end
	--: is_function(command.sources, { String }, { OfFfprobe })
	function command.sinks(value) return made({ "-sinks", words.text(value) }, {  }) end
	--: is_function(command.sinks, { String }, { OfFfprobe })
	function command.loglevel(value) return made({ "-loglevel", words.text(value) }, {  }) end
	--: is_function(command.loglevel, { String }, { OfFfprobe })
	function command.report() return made({ "-report" }, {}) end
	--: is_function(command.report, {  }, { OfFfprobe })
	function command.hide_banner() return made({ "-hide_banner" }, {}) end
	--: is_function(command.hide_banner, {  }, { OfFfprobe })
	function command.cpuflags(value) return made({ "-cpuflags", words.text(value) }, {  }) end
	--: is_function(command.cpuflags, { String }, { OfFfprobe })
	function command.cpucount(value) return made({ "-cpucount", words.number(value) }, {  }) end
	--: is_function(command.cpucount, { Number }, { OfFfprobe })
	function command.max_alloc(value) return made({ "-max_alloc", words.text(value) }, {  }) end
	--: is_function(command.max_alloc, { String }, { OfFfprobe })
	function command.f(value) return made({ "-f", words.text(value) }, {  }) end
	--: is_function(command.f, { String }, { OfFfprobe })
	function command.unit() return made({ "-unit" }, {}) end
	--: is_function(command.unit, {  }, { OfFfprobe })
	function command.prefix() return made({ "-prefix" }, {}) end
	--: is_function(command.prefix, {  }, { OfFfprobe })
	function command.byte_binary_prefix() return made({ "-byte_binary_prefix" }, {}) end
	--: is_function(command.byte_binary_prefix, {  }, { OfFfprobe })
	function command.sexagesimal() return made({ "-sexagesimal" }, {}) end
	--: is_function(command.sexagesimal, {  }, { OfFfprobe })
	function command.pretty() return made({ "-pretty" }, {}) end
	--: is_function(command.pretty, {  }, { OfFfprobe })
	function command.output_format(value) return made({ "-output_format", words.text(value) }, {  }) end
	--: is_function(command.output_format, { String }, { OfFfprobe })
	function command.of(value) return made({ "-of", words.text(value) }, {  }) end
	--: is_function(command.of, { String }, { OfFfprobe })
	function command.print_format(value) return made({ "-print_format", words.text(value) }, {  }) end
	--: is_function(command.print_format, { String }, { OfFfprobe })
	function command.sections() return made({ "-sections" }, {}) end
	--: is_function(command.sections, {  }, { OfFfprobe })
	function command.select_streams(value) return made({ "-select_streams", words.text(value) }, {  }) end
	--: is_function(command.select_streams, { String }, { OfFfprobe })
	function command.show_data() return made({ "-show_data" }, {}) end
	--: is_function(command.show_data, {  }, { OfFfprobe })
	function command.show_data_hash(value) return made({ "-show_data_hash", words.text(value) }, {  }) end
	--: is_function(command.show_data_hash, { String }, { OfFfprobe })
	function command.data_dump_format(value) return made({ "-data_dump_format", words.text(value) }, {  }) end
	--: is_function(command.data_dump_format, { String }, { OfFfprobe })
	function command.show_error() return made({ "-show_error" }, {}) end
	--: is_function(command.show_error, {  }, { OfFfprobe })
	function command.show_format() return made({ "-show_format" }, {}) end
	--: is_function(command.show_format, {  }, { OfFfprobe })
	function command.show_entries(value) return made({ "-show_entries", words.text(value) }, {  }) end
	--: is_function(command.show_entries, { String }, { OfFfprobe })
	function command.show_packets() return made({ "-show_packets" }, {}) end
	--: is_function(command.show_packets, {  }, { OfFfprobe })
	function command.show_frames() return made({ "-show_frames" }, {}) end
	--: is_function(command.show_frames, {  }, { OfFfprobe })
	function command.show_log(value) return made({ "-show_log", words.text(value) }, {  }) end
	--: is_function(command.show_log, { String }, { OfFfprobe })
	function command.show_streams() return made({ "-show_streams" }, {}) end
	--: is_function(command.show_streams, {  }, { OfFfprobe })
	function command.show_programs() return made({ "-show_programs" }, {}) end
	--: is_function(command.show_programs, {  }, { OfFfprobe })
	function command.show_stream_groups() return made({ "-show_stream_groups" }, {}) end
	--: is_function(command.show_stream_groups, {  }, { OfFfprobe })
	function command.show_chapters() return made({ "-show_chapters" }, {}) end
	--: is_function(command.show_chapters, {  }, { OfFfprobe })
	function command.count_frames() return made({ "-count_frames" }, {}) end
	--: is_function(command.count_frames, {  }, { OfFfprobe })
	function command.count_packets() return made({ "-count_packets" }, {}) end
	--: is_function(command.count_packets, {  }, { OfFfprobe })
	function command.read_intervals(value) return made({ "-read_intervals", words.text(value) }, {  }) end
	--: is_function(command.read_intervals, { String }, { OfFfprobe })
	function command.show_private_data() return made({ "-show_private_data" }, {}) end
	--: is_function(command.show_private_data, {  }, { OfFfprobe })
	function command.private() return made({ "-private" }, {}) end
	--: is_function(command.private, {  }, { OfFfprobe })
	function command.show_program_version() return made({ "-show_program_version" }, {}) end
	--: is_function(command.show_program_version, {  }, { OfFfprobe })
	function command.show_library_versions() return made({ "-show_library_versions" }, {}) end
	--: is_function(command.show_library_versions, {  }, { OfFfprobe })
	function command.show_versions() return made({ "-show_versions" }, {}) end
	--: is_function(command.show_versions, {  }, { OfFfprobe })
	function command.show_pixel_formats() return made({ "-show_pixel_formats" }, {}) end
	--: is_function(command.show_pixel_formats, {  }, { OfFfprobe })
	function command.show_optional_fields(value) return made({ "-show_optional_fields", words.text(value) }, {  }) end
	--: is_function(command.show_optional_fields, { String }, { OfFfprobe })
	function command.analyze_frames() return made({ "-analyze_frames" }, {}) end
	--: is_function(command.analyze_frames, {  }, { OfFfprobe })
	function command.bitexact() return made({ "-bitexact" }, {}) end
	--: is_function(command.bitexact, {  }, { OfFfprobe })
	function command.i(value) return made({ "-i", words.text(value) }, {  }) end
	--: is_function(command.i, { String }, { OfFfprobe })
	function command.o(value) return made({ "-o", words.text(value) }, {  }) end
	--: is_function(command.o, { String }, { OfFfprobe })
	function command.c(value) return made({ "-c" .. words.text(value) }, {  }) end
	--: is_function(command.c, { String }, { OfFfprobe })
	function command.codec(value) return made({ "-codec" .. words.text(value) }, {  }) end
	--: is_function(command.codec, { String }, { OfFfprobe })
	M.itself = command
end

return M
