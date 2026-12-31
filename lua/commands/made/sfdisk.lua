-- Made by lua/commands/from_manuals/write_lua.lua from sfdisk.8. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfSfdisk = { is = "sfdisk", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSfdisk, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSfdisk)
		return { is = "sfdisk", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSfdisk))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sfdisk", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSfdisk)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSfdisk)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSfdisk)
		return made({ words.checked_text(value) }, {})
	end
	function command.N(value)
		--: is(value, Number)
		--: returns(OfSfdisk)
		return made({ "-N", words.text_from_number(value) }, {  })
	end
	function command.activate(values)
		--: is(values, List(String))
		--: returns(OfSfdisk)
		local list = { "--activate" } for _, value in ipairs(values) do list[#list + 1] = words.checked_text(value) end return made(list, {})
	end
	function command.backup_pt_sectors(value)
		--: is(value, String)
		--: returns(OfSfdisk)
		return made({ "--backup-pt-sectors", words.checked_text(value) }, {  })
	end
	function command.delete(values)
		--: is(values, List(String))
		--: returns(OfSfdisk)
		local list = { "--delete" } for _, value in ipairs(values) do list[#list + 1] = words.checked_text(value) end return made(list, {})
	end
	function command.dump(value)
		--: is(value, String)
		--: returns(OfSfdisk)
		return made({ "--dump", words.checked_text(value) }, {  })
	end
	function command.show_geometry(value)
		--: is(value, Optional(String))
		--: returns(OfSfdisk)
		if value then return made({ "--show-geometry", words.checked_text(value) }, {  }) end return made({ "--show-geometry" }, {})
	end
	function command.json(value)
		--: is(value, String)
		--: returns(OfSfdisk)
		return made({ "--json", words.checked_text(value) }, {  })
	end
	function command.list(value)
		--: is(value, Optional(String))
		--: returns(OfSfdisk)
		if value then return made({ "--list", words.checked_text(value) }, {  }) end return made({ "--list" }, {})
	end
	function command.list_free(value)
		--: is(value, Optional(String))
		--: returns(OfSfdisk)
		if value then return made({ "--list-free", words.checked_text(value) }, {  }) end return made({ "--list-free" }, {})
	end
	function command.part_attrs(values)
		--: is(values, List(String))
		--: returns(OfSfdisk)
		local list = { "--part-attrs" } for _, value in ipairs(values) do list[#list + 1] = words.checked_text(value) end return made(list, {})
	end
	function command.part_label(values)
		--: is(values, List(String))
		--: returns(OfSfdisk)
		local list = { "--part-label" } for _, value in ipairs(values) do list[#list + 1] = words.checked_text(value) end return made(list, {})
	end
	function command.part_type(values)
		--: is(values, List(String))
		--: returns(OfSfdisk)
		local list = { "--part-type" } for _, value in ipairs(values) do list[#list + 1] = words.checked_text(value) end return made(list, {})
	end
	function command.part_uuid(values)
		--: is(values, List(String))
		--: returns(OfSfdisk)
		local list = { "--part-uuid" } for _, value in ipairs(values) do list[#list + 1] = words.checked_text(value) end return made(list, {})
	end
	function command.disk_id(values)
		--: is(values, List(String))
		--: returns(OfSfdisk)
		local list = { "--disk-id" } for _, value in ipairs(values) do list[#list + 1] = words.checked_text(value) end return made(list, {})
	end
	function command.discard_free(value)
		--: is(value, String)
		--: returns(OfSfdisk)
		return made({ "--discard-free", words.checked_text(value) }, {  })
	end
	function command.reorder(value)
		--: is(value, String)
		--: returns(OfSfdisk)
		return made({ "--reorder", words.checked_text(value) }, {  })
	end
	function command.show_size(value)
		--: is(value, Optional(String))
		--: returns(OfSfdisk)
		if value then return made({ "--show-size", words.checked_text(value) }, {  }) end return made({ "--show-size" }, {})
	end
	function command.list_types()
		--: returns(OfSfdisk)
		return made({ "--list-types" }, {})
	end
	function command.verify(value)
		--: is(value, Optional(String))
		--: returns(OfSfdisk)
		if value then return made({ "--verify", words.checked_text(value) }, {  }) end return made({ "--verify" }, {})
	end
	function command.relocate(value, value_2)
		--: is(value, String); is(value_2, String)
		--: returns(OfSfdisk)
		return made({ "--relocate", words.checked_text(value), words.checked_text(value_2) }, {  })
	end
	function command.append()
		--: returns(OfSfdisk)
		return made({ "--append" }, {})
	end
	function command.backup()
		--: returns(OfSfdisk)
		return made({ "--backup" }, {})
	end
	function command.bytes()
		--: returns(OfSfdisk)
		return made({ "--bytes" }, {})
	end
	function command.color(value)
		--: is(value, Optional(String))
		--: returns(OfSfdisk)
		if value then return made({ "--color=" .. words.checked_text(value) }, {  }) end return made({ "--color" }, {})
	end
	function command.force()
		--: returns(OfSfdisk)
		return made({ "--force" }, {})
	end
	function command.Linux()
		--: returns(OfSfdisk)
		return made({ "--Linux" }, {})
	end
	function command.lock(value)
		--: is(value, Optional(String))
		--: returns(OfSfdisk)
		if value then return made({ "--lock=" .. words.checked_text(value) }, {  }) end return made({ "--lock" }, {})
	end
	function command.no_act()
		--: returns(OfSfdisk)
		return made({ "--no-act" }, {})
	end
	function command.no_reread()
		--: returns(OfSfdisk)
		return made({ "--no-reread" }, {})
	end
	function command.no_tell_kernel()
		--: returns(OfSfdisk)
		return made({ "--no-tell-kernel" }, {})
	end
	function command.backup_file(value)
		--: is(value, Place)
		--: returns(OfSfdisk)
		return made({ "--backup-file", value.path }, { value })
	end
	function command.move_data(value)
		--: is(value, Optional(Place))
		--: returns(OfSfdisk)
		if value then return made({ "--move-data=" .. value.path }, { value }) end return made({ "--move-data" }, {})
	end
	function command.move_use_fsync()
		--: returns(OfSfdisk)
		return made({ "--move-use-fsync" }, {})
	end
	function command.output(value)
		--: is(value, String)
		--: returns(OfSfdisk)
		return made({ "--output", words.checked_text(value) }, {  })
	end
	function command.quiet()
		--: returns(OfSfdisk)
		return made({ "--quiet" }, {})
	end
	function command.sector_size(value)
		--: is(value, String)
		--: returns(OfSfdisk)
		return made({ "--sector-size", words.checked_text(value) }, {  })
	end
	function command.unit(value)
		--: is(value, String)
		--: returns(OfSfdisk)
		return made({ "--unit", words.checked_text(value) }, {  })
	end
	function command.label(value)
		--: is(value, String)
		--: returns(OfSfdisk)
		return made({ "--label", words.checked_text(value) }, {  })
	end
	function command.label_nested(value)
		--: is(value, String)
		--: returns(OfSfdisk)
		return made({ "--label-nested", words.checked_text(value) }, {  })
	end
	function command.wipe(value)
		--: is(value, String)
		--: returns(OfSfdisk)
		return made({ "--wipe", words.checked_text(value) }, {  })
	end
	function command.wipe_partitions(value)
		--: is(value, String)
		--: returns(OfSfdisk)
		return made({ "--wipe-partitions", words.checked_text(value) }, {  })
	end
	function command.help()
		--: returns(OfSfdisk)
		return made({ "--help" }, {})
	end
	function command.version()
		--: returns(OfSfdisk)
		return made({ "--version" }, {})
	end
	M.itself = command
end

--: OfSfdiskDoes = { is = "sfdisk does", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSfdiskDoes, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSfdiskDoes)
		return { is = "sfdisk does", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSfdiskDoes))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sfdisk", { "does" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSfdiskDoes)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSfdiskDoes)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSfdiskDoes)
		return made({ words.checked_text(value) }, {})
	end
	M.does = command
end

return M
