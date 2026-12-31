-- Made by lua/commands/from_manuals/write_lua.lua from ffprobe.1. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfFfprobe = { is = "ffprobe", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfFfprobe, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfFfprobe)
		return { is = "ffprobe", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfFfprobe))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("ffprobe", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfFfprobe)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfFfprobe)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfFfprobe)
		return made({ words.checked_text(value) }, {})
	end
	function command.license()
		--: returns(OfFfprobe)
		return made({ "-license" }, {})
	end
	function command.help(value)
		--: is(value, Optional(String))
		--: returns(OfFfprobe)
		if value then return made({ "-help", words.checked_text(value) }, {  }) end return made({ "-help" }, {})
	end
	function command.help_(value)
		--: is(value, Optional(String))
		--: returns(OfFfprobe)
		if value then return made({ "--help", words.checked_text(value) }, {  }) end return made({ "--help" }, {})
	end
	function command.version()
		--: returns(OfFfprobe)
		return made({ "-version" }, {})
	end
	function command.buildconf()
		--: returns(OfFfprobe)
		return made({ "-buildconf" }, {})
	end
	function command.formats()
		--: returns(OfFfprobe)
		return made({ "-formats" }, {})
	end
	function command.demuxers()
		--: returns(OfFfprobe)
		return made({ "-demuxers" }, {})
	end
	function command.muxers()
		--: returns(OfFfprobe)
		return made({ "-muxers" }, {})
	end
	function command.devices()
		--: returns(OfFfprobe)
		return made({ "-devices" }, {})
	end
	function command.codecs()
		--: returns(OfFfprobe)
		return made({ "-codecs" }, {})
	end
	function command.decoders()
		--: returns(OfFfprobe)
		return made({ "-decoders" }, {})
	end
	function command.encoders()
		--: returns(OfFfprobe)
		return made({ "-encoders" }, {})
	end
	function command.bsfs()
		--: returns(OfFfprobe)
		return made({ "-bsfs" }, {})
	end
	function command.protocols()
		--: returns(OfFfprobe)
		return made({ "-protocols" }, {})
	end
	function command.filters()
		--: returns(OfFfprobe)
		return made({ "-filters" }, {})
	end
	function command.pix_fmts()
		--: returns(OfFfprobe)
		return made({ "-pix_fmts" }, {})
	end
	function command.sample_fmts()
		--: returns(OfFfprobe)
		return made({ "-sample_fmts" }, {})
	end
	function command.layouts()
		--: returns(OfFfprobe)
		return made({ "-layouts" }, {})
	end
	function command.dispositions()
		--: returns(OfFfprobe)
		return made({ "-dispositions" }, {})
	end
	function command.colors()
		--: returns(OfFfprobe)
		return made({ "-colors" }, {})
	end
	function command.sources(value)
		--: is(value, String)
		--: returns(OfFfprobe)
		return made({ "-sources", words.checked_text(value) }, {  })
	end
	function command.sinks(value)
		--: is(value, String)
		--: returns(OfFfprobe)
		return made({ "-sinks", words.checked_text(value) }, {  })
	end
	function command.loglevel(value)
		--: is(value, String)
		--: returns(OfFfprobe)
		return made({ "-loglevel", words.checked_text(value) }, {  })
	end
	function command.report()
		--: returns(OfFfprobe)
		return made({ "-report" }, {})
	end
	function command.hide_banner()
		--: returns(OfFfprobe)
		return made({ "-hide_banner" }, {})
	end
	function command.cpuflags(value)
		--: is(value, String)
		--: returns(OfFfprobe)
		return made({ "-cpuflags", words.checked_text(value) }, {  })
	end
	function command.cpucount(value)
		--: is(value, Number)
		--: returns(OfFfprobe)
		return made({ "-cpucount", words.text_from_number(value) }, {  })
	end
	function command.max_alloc(value)
		--: is(value, String)
		--: returns(OfFfprobe)
		return made({ "-max_alloc", words.checked_text(value) }, {  })
	end
	function command.f(value)
		--: is(value, String)
		--: returns(OfFfprobe)
		return made({ "-f", words.checked_text(value) }, {  })
	end
	function command.unit()
		--: returns(OfFfprobe)
		return made({ "-unit" }, {})
	end
	function command.prefix()
		--: returns(OfFfprobe)
		return made({ "-prefix" }, {})
	end
	function command.byte_binary_prefix()
		--: returns(OfFfprobe)
		return made({ "-byte_binary_prefix" }, {})
	end
	function command.sexagesimal()
		--: returns(OfFfprobe)
		return made({ "-sexagesimal" }, {})
	end
	function command.pretty()
		--: returns(OfFfprobe)
		return made({ "-pretty" }, {})
	end
	function command.output_format(value)
		--: is(value, String)
		--: returns(OfFfprobe)
		return made({ "-output_format", words.checked_text(value) }, {  })
	end
	function command.of(value)
		--: is(value, String)
		--: returns(OfFfprobe)
		return made({ "-of", words.checked_text(value) }, {  })
	end
	function command.print_format(value)
		--: is(value, String)
		--: returns(OfFfprobe)
		return made({ "-print_format", words.checked_text(value) }, {  })
	end
	function command.sections()
		--: returns(OfFfprobe)
		return made({ "-sections" }, {})
	end
	function command.select_streams(value)
		--: is(value, String)
		--: returns(OfFfprobe)
		return made({ "-select_streams", words.checked_text(value) }, {  })
	end
	function command.show_data()
		--: returns(OfFfprobe)
		return made({ "-show_data" }, {})
	end
	function command.show_data_hash(value)
		--: is(value, String)
		--: returns(OfFfprobe)
		return made({ "-show_data_hash", words.checked_text(value) }, {  })
	end
	function command.data_dump_format(value)
		--: is(value, String)
		--: returns(OfFfprobe)
		return made({ "-data_dump_format", words.checked_text(value) }, {  })
	end
	function command.show_error()
		--: returns(OfFfprobe)
		return made({ "-show_error" }, {})
	end
	function command.show_format()
		--: returns(OfFfprobe)
		return made({ "-show_format" }, {})
	end
	function command.show_entries(value)
		--: is(value, String)
		--: returns(OfFfprobe)
		return made({ "-show_entries", words.checked_text(value) }, {  })
	end
	function command.show_packets()
		--: returns(OfFfprobe)
		return made({ "-show_packets" }, {})
	end
	function command.show_frames()
		--: returns(OfFfprobe)
		return made({ "-show_frames" }, {})
	end
	function command.show_log(value)
		--: is(value, String)
		--: returns(OfFfprobe)
		return made({ "-show_log", words.checked_text(value) }, {  })
	end
	function command.show_streams()
		--: returns(OfFfprobe)
		return made({ "-show_streams" }, {})
	end
	function command.show_programs()
		--: returns(OfFfprobe)
		return made({ "-show_programs" }, {})
	end
	function command.show_stream_groups()
		--: returns(OfFfprobe)
		return made({ "-show_stream_groups" }, {})
	end
	function command.show_chapters()
		--: returns(OfFfprobe)
		return made({ "-show_chapters" }, {})
	end
	function command.count_frames()
		--: returns(OfFfprobe)
		return made({ "-count_frames" }, {})
	end
	function command.count_packets()
		--: returns(OfFfprobe)
		return made({ "-count_packets" }, {})
	end
	function command.read_intervals(value)
		--: is(value, String)
		--: returns(OfFfprobe)
		return made({ "-read_intervals", words.checked_text(value) }, {  })
	end
	function command.show_private_data()
		--: returns(OfFfprobe)
		return made({ "-show_private_data" }, {})
	end
	function command.private()
		--: returns(OfFfprobe)
		return made({ "-private" }, {})
	end
	function command.show_program_version()
		--: returns(OfFfprobe)
		return made({ "-show_program_version" }, {})
	end
	function command.show_library_versions()
		--: returns(OfFfprobe)
		return made({ "-show_library_versions" }, {})
	end
	function command.show_versions()
		--: returns(OfFfprobe)
		return made({ "-show_versions" }, {})
	end
	function command.show_pixel_formats()
		--: returns(OfFfprobe)
		return made({ "-show_pixel_formats" }, {})
	end
	function command.show_optional_fields(value)
		--: is(value, String)
		--: returns(OfFfprobe)
		return made({ "-show_optional_fields", words.checked_text(value) }, {  })
	end
	function command.analyze_frames()
		--: returns(OfFfprobe)
		return made({ "-analyze_frames" }, {})
	end
	function command.bitexact()
		--: returns(OfFfprobe)
		return made({ "-bitexact" }, {})
	end
	function command.i(value)
		--: is(value, String)
		--: returns(OfFfprobe)
		return made({ "-i", words.checked_text(value) }, {  })
	end
	function command.o(value)
		--: is(value, String)
		--: returns(OfFfprobe)
		return made({ "-o", words.checked_text(value) }, {  })
	end
	function command.c(value)
		--: is(value, String)
		--: returns(OfFfprobe)
		return made({ "-c" .. words.checked_text(value) }, {  })
	end
	function command.codec(value)
		--: is(value, String)
		--: returns(OfFfprobe)
		return made({ "-codec" .. words.checked_text(value) }, {  })
	end
	M.itself = command
end

return M
