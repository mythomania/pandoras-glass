-- Made by lua/commands/from_manuals/typed.lua from blkid.8. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfBlkid = { is = "blkid", words = List(String), places = List(Place) }
--: extends(OfBlkid, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "blkid", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfBlkid })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("blkid", {  }, list)
	 end
	--: is_function(command.call, { List(OfBlkid) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfBlkid })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfBlkid })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfBlkid })
	function command.label(value) return made({ "--label", words.text(value) }, {  }) end
	--: is_function(command.label, { String }, { OfBlkid })
	function command.uuid(value) return made({ "--uuid", words.text(value) }, {  }) end
	--: is_function(command.uuid, { String }, { OfBlkid })
	function command.no_encoding() return made({ "--no-encoding" }, {}) end
	--: is_function(command.no_encoding, {  }, { OfBlkid })
	function command.garbage_collect() return made({ "--garbage-collect" }, {}) end
	--: is_function(command.garbage_collect, {  }, { OfBlkid })
	function command.list_one() return made({ "--list-one" }, {}) end
	--: is_function(command.list_one, {  }, { OfBlkid })
	function command.cache_file(value) return made({ "--cache-file", value.path }, { value }) end
	--: is_function(command.cache_file, { Place }, { OfBlkid })
	function command.output(value) return made({ "--output", words.text(value) }, {  }) end
	--: is_function(command.output, { String }, { OfBlkid })
	function command.match_tag(value) return made({ "--match-tag", words.text(value) }, {  }) end
	--: is_function(command.match_tag, { String }, { OfBlkid })
	function command.match_token(value) return made({ "--match-token", words.text(value) }, {  }) end
	--: is_function(command.match_token, { String }, { OfBlkid })
	function command.probe() return made({ "--probe" }, {}) end
	--: is_function(command.probe, {  }, { OfBlkid })
	function command.offset(value) return made({ "--offset", words.text(value) }, {  }) end
	--: is_function(command.offset, { String }, { OfBlkid })
	function command.size(value) return made({ "--size", words.text(value) }, {  }) end
	--: is_function(command.size, { String }, { OfBlkid })
	function command.match_types(value) return made({ "--match-types", words.text(value) }, {  }) end
	--: is_function(command.match_types, { String }, { OfBlkid })
	function command.usages(value) return made({ "--usages", words.text(value) }, {  }) end
	--: is_function(command.usages, { String }, { OfBlkid })
	function command.no_part_details() return made({ "--no-part-details" }, {}) end
	--: is_function(command.no_part_details, {  }, { OfBlkid })
	function command.info() return made({ "--info" }, {}) end
	--: is_function(command.info, {  }, { OfBlkid })
	function command.cache_file_(value) return made({ "--cache-file", words.text(value) }, {  }) end
	--: is_function(command.cache_file_, { String }, { OfBlkid })
	function command.no_encoding_() return made({ "--no-encoding" }, {}) end
	--: is_function(command.no_encoding_, {  }, { OfBlkid })
	function command.no_part_details_() return made({ "--no-part-details" }, {}) end
	--: is_function(command.no_part_details_, {  }, { OfBlkid })
	function command.garbage_collect_() return made({ "--garbage-collect" }, {}) end
	--: is_function(command.garbage_collect_, {  }, { OfBlkid })
	function command.hint(value) return made({ "--hint", words.text(value) }, {  }) end
	--: is_function(command.hint, { String }, { OfBlkid })
	function command.info_() return made({ "--info" }, {}) end
	--: is_function(command.info_, {  }, { OfBlkid })
	function command.list_filesystems() return made({ "--list-filesystems" }, {}) end
	--: is_function(command.list_filesystems, {  }, { OfBlkid })
	function command.list_one_() return made({ "--list-one" }, {}) end
	--: is_function(command.list_one_, {  }, { OfBlkid })
	function command.label_(value) return made({ "--label", words.text(value) }, {  }) end
	--: is_function(command.label_, { String }, { OfBlkid })
	function command.match_types_(value) return made({ "--match-types", words.text(value) }, {  }) end
	--: is_function(command.match_types_, { String }, { OfBlkid })
	function command.output_(value) return made({ "--output", words.text(value) }, {  }) end
	--: is_function(command.output_, { String }, { OfBlkid })
	function command.offset_(value) return made({ "--offset", words.text(value) }, {  }) end
	--: is_function(command.offset_, { String }, { OfBlkid })
	function command.probe_() return made({ "--probe" }, {}) end
	--: is_function(command.probe_, {  }, { OfBlkid })
	function command.match_tag_(value) return made({ "--match-tag", words.text(value) }, {  }) end
	--: is_function(command.match_tag_, { String }, { OfBlkid })
	function command.size_(value) return made({ "--size", words.text(value) }, {  }) end
	--: is_function(command.size_, { String }, { OfBlkid })
	function command.match_token_(value) return made({ "--match-token", words.text(value) }, {  }) end
	--: is_function(command.match_token_, { String }, { OfBlkid })
	function command.usages_(value) return made({ "--usages", words.text(value) }, {  }) end
	--: is_function(command.usages_, { String }, { OfBlkid })
	function command.uuid_(value) return made({ "--uuid", words.text(value) }, {  }) end
	--: is_function(command.uuid_, { String }, { OfBlkid })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfBlkid })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfBlkid })
	M.itself = command
end

return M
