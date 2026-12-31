-- Made by lua/commands/from_manuals/write_lua.lua from blkid.8. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfBlkid = { is = "blkid", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfBlkid, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfBlkid)
		return { is = "blkid", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfBlkid))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("blkid", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfBlkid)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfBlkid)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfBlkid)
		return made({ words.checked_text(value) }, {})
	end
	function command.label(value)
		--: is(value, String)
		--: returns(OfBlkid)
		return made({ "--label", words.checked_text(value) }, {  })
	end
	function command.uuid(value)
		--: is(value, String)
		--: returns(OfBlkid)
		return made({ "--uuid", words.checked_text(value) }, {  })
	end
	function command.no_encoding()
		--: returns(OfBlkid)
		return made({ "--no-encoding" }, {})
	end
	function command.garbage_collect()
		--: returns(OfBlkid)
		return made({ "--garbage-collect" }, {})
	end
	function command.list_one()
		--: returns(OfBlkid)
		return made({ "--list-one" }, {})
	end
	function command.cache_file(value)
		--: is(value, Place)
		--: returns(OfBlkid)
		return made({ "--cache-file", value.path }, { value })
	end
	function command.output(value)
		--: is(value, String)
		--: returns(OfBlkid)
		return made({ "--output", words.checked_text(value) }, {  })
	end
	function command.match_tag(value)
		--: is(value, String)
		--: returns(OfBlkid)
		return made({ "--match-tag", words.checked_text(value) }, {  })
	end
	function command.match_token(value)
		--: is(value, String)
		--: returns(OfBlkid)
		return made({ "--match-token", words.checked_text(value) }, {  })
	end
	function command.probe()
		--: returns(OfBlkid)
		return made({ "--probe" }, {})
	end
	function command.offset(value)
		--: is(value, String)
		--: returns(OfBlkid)
		return made({ "--offset", words.checked_text(value) }, {  })
	end
	function command.size(value)
		--: is(value, String)
		--: returns(OfBlkid)
		return made({ "--size", words.checked_text(value) }, {  })
	end
	function command.match_types(value)
		--: is(value, String)
		--: returns(OfBlkid)
		return made({ "--match-types", words.checked_text(value) }, {  })
	end
	function command.usages(value)
		--: is(value, String)
		--: returns(OfBlkid)
		return made({ "--usages", words.checked_text(value) }, {  })
	end
	function command.no_part_details()
		--: returns(OfBlkid)
		return made({ "--no-part-details" }, {})
	end
	function command.info()
		--: returns(OfBlkid)
		return made({ "--info" }, {})
	end
	function command.cache_file_(value)
		--: is(value, String)
		--: returns(OfBlkid)
		return made({ "--cache-file", words.checked_text(value) }, {  })
	end
	function command.no_encoding_()
		--: returns(OfBlkid)
		return made({ "--no-encoding" }, {})
	end
	function command.no_part_details_()
		--: returns(OfBlkid)
		return made({ "--no-part-details" }, {})
	end
	function command.garbage_collect_()
		--: returns(OfBlkid)
		return made({ "--garbage-collect" }, {})
	end
	function command.hint(value)
		--: is(value, String)
		--: returns(OfBlkid)
		return made({ "--hint", words.checked_text(value) }, {  })
	end
	function command.info_()
		--: returns(OfBlkid)
		return made({ "--info" }, {})
	end
	function command.list_filesystems()
		--: returns(OfBlkid)
		return made({ "--list-filesystems" }, {})
	end
	function command.list_one_()
		--: returns(OfBlkid)
		return made({ "--list-one" }, {})
	end
	function command.label_(value)
		--: is(value, String)
		--: returns(OfBlkid)
		return made({ "--label", words.checked_text(value) }, {  })
	end
	function command.match_types_(value)
		--: is(value, String)
		--: returns(OfBlkid)
		return made({ "--match-types", words.checked_text(value) }, {  })
	end
	function command.output_(value)
		--: is(value, String)
		--: returns(OfBlkid)
		return made({ "--output", words.checked_text(value) }, {  })
	end
	function command.offset_(value)
		--: is(value, String)
		--: returns(OfBlkid)
		return made({ "--offset", words.checked_text(value) }, {  })
	end
	function command.probe_()
		--: returns(OfBlkid)
		return made({ "--probe" }, {})
	end
	function command.match_tag_(value)
		--: is(value, String)
		--: returns(OfBlkid)
		return made({ "--match-tag", words.checked_text(value) }, {  })
	end
	function command.size_(value)
		--: is(value, String)
		--: returns(OfBlkid)
		return made({ "--size", words.checked_text(value) }, {  })
	end
	function command.match_token_(value)
		--: is(value, String)
		--: returns(OfBlkid)
		return made({ "--match-token", words.checked_text(value) }, {  })
	end
	function command.usages_(value)
		--: is(value, String)
		--: returns(OfBlkid)
		return made({ "--usages", words.checked_text(value) }, {  })
	end
	function command.uuid_(value)
		--: is(value, String)
		--: returns(OfBlkid)
		return made({ "--uuid", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfBlkid)
		return made({ "--help" }, {})
	end
	function command.version()
		--: returns(OfBlkid)
		return made({ "--version" }, {})
	end
	M.itself = command
end

return M
