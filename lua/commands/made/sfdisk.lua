-- Made by lua/commands/from_manuals/typed.lua from sfdisk.8. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfSfdisk = { is = "sfdisk", words = List(String), places = List(Place) }
--: extends(OfSfdisk, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sfdisk", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSfdisk })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sfdisk", {  }, list)
	 end
	--: is_function(command.call, { List(OfSfdisk) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSfdisk })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSfdisk })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSfdisk })
	function command.N(value) return made({ "-N", words.number(value) }, {  }) end
	--: is_function(command.N, { Number }, { OfSfdisk })
	function command.activate(values) local list = { "--activate" } for _, value in ipairs(values) do list[#list + 1] = words.text(value) end return made(list, {}) end
	--: is_function(command.activate, { List(String) }, { OfSfdisk })
	function command.backup_pt_sectors(value) return made({ "--backup-pt-sectors", words.text(value) }, {  }) end
	--: is_function(command.backup_pt_sectors, { String }, { OfSfdisk })
	function command.delete(values) local list = { "--delete" } for _, value in ipairs(values) do list[#list + 1] = words.text(value) end return made(list, {}) end
	--: is_function(command.delete, { List(String) }, { OfSfdisk })
	function command.dump(value) return made({ "--dump", words.text(value) }, {  }) end
	--: is_function(command.dump, { String }, { OfSfdisk })
	function command.show_geometry(value) if value then return made({ "--show-geometry", words.text(value) }, {  }) end return made({ "--show-geometry" }, {}) end
	--: is_function(command.show_geometry, { Optional(String) }, { OfSfdisk })
	function command.json(value) return made({ "--json", words.text(value) }, {  }) end
	--: is_function(command.json, { String }, { OfSfdisk })
	function command.list(value) if value then return made({ "--list", words.text(value) }, {  }) end return made({ "--list" }, {}) end
	--: is_function(command.list, { Optional(String) }, { OfSfdisk })
	function command.list_free(value) if value then return made({ "--list-free", words.text(value) }, {  }) end return made({ "--list-free" }, {}) end
	--: is_function(command.list_free, { Optional(String) }, { OfSfdisk })
	function command.part_attrs(values) local list = { "--part-attrs" } for _, value in ipairs(values) do list[#list + 1] = words.text(value) end return made(list, {}) end
	--: is_function(command.part_attrs, { List(String) }, { OfSfdisk })
	function command.part_label(values) local list = { "--part-label" } for _, value in ipairs(values) do list[#list + 1] = words.text(value) end return made(list, {}) end
	--: is_function(command.part_label, { List(String) }, { OfSfdisk })
	function command.part_type(values) local list = { "--part-type" } for _, value in ipairs(values) do list[#list + 1] = words.text(value) end return made(list, {}) end
	--: is_function(command.part_type, { List(String) }, { OfSfdisk })
	function command.part_uuid(values) local list = { "--part-uuid" } for _, value in ipairs(values) do list[#list + 1] = words.text(value) end return made(list, {}) end
	--: is_function(command.part_uuid, { List(String) }, { OfSfdisk })
	function command.disk_id(values) local list = { "--disk-id" } for _, value in ipairs(values) do list[#list + 1] = words.text(value) end return made(list, {}) end
	--: is_function(command.disk_id, { List(String) }, { OfSfdisk })
	function command.discard_free(value) return made({ "--discard-free", words.text(value) }, {  }) end
	--: is_function(command.discard_free, { String }, { OfSfdisk })
	function command.reorder(value) return made({ "--reorder", words.text(value) }, {  }) end
	--: is_function(command.reorder, { String }, { OfSfdisk })
	function command.show_size(value) if value then return made({ "--show-size", words.text(value) }, {  }) end return made({ "--show-size" }, {}) end
	--: is_function(command.show_size, { Optional(String) }, { OfSfdisk })
	function command.list_types() return made({ "--list-types" }, {}) end
	--: is_function(command.list_types, {  }, { OfSfdisk })
	function command.verify(value) if value then return made({ "--verify", words.text(value) }, {  }) end return made({ "--verify" }, {}) end
	--: is_function(command.verify, { Optional(String) }, { OfSfdisk })
	function command.relocate(value, value_2) return made({ "--relocate", words.text(value), words.text(value_2) }, {  }) end
	--: is_function(command.relocate, { String, String }, { OfSfdisk })
	function command.append() return made({ "--append" }, {}) end
	--: is_function(command.append, {  }, { OfSfdisk })
	function command.backup() return made({ "--backup" }, {}) end
	--: is_function(command.backup, {  }, { OfSfdisk })
	function command.bytes() return made({ "--bytes" }, {}) end
	--: is_function(command.bytes, {  }, { OfSfdisk })
	function command.color(value) if value then return made({ "--color=" .. words.text(value) }, {  }) end return made({ "--color" }, {}) end
	--: is_function(command.color, { Optional(String) }, { OfSfdisk })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfSfdisk })
	function command.Linux() return made({ "--Linux" }, {}) end
	--: is_function(command.Linux, {  }, { OfSfdisk })
	function command.lock(value) if value then return made({ "--lock=" .. words.text(value) }, {  }) end return made({ "--lock" }, {}) end
	--: is_function(command.lock, { Optional(String) }, { OfSfdisk })
	function command.no_act() return made({ "--no-act" }, {}) end
	--: is_function(command.no_act, {  }, { OfSfdisk })
	function command.no_reread() return made({ "--no-reread" }, {}) end
	--: is_function(command.no_reread, {  }, { OfSfdisk })
	function command.no_tell_kernel() return made({ "--no-tell-kernel" }, {}) end
	--: is_function(command.no_tell_kernel, {  }, { OfSfdisk })
	function command.backup_file(value) return made({ "--backup-file", value.path }, { value }) end
	--: is_function(command.backup_file, { Place }, { OfSfdisk })
	function command.move_data(value) if value then return made({ "--move-data=" .. value.path }, { value }) end return made({ "--move-data" }, {}) end
	--: is_function(command.move_data, { Optional(Place) }, { OfSfdisk })
	function command.move_use_fsync() return made({ "--move-use-fsync" }, {}) end
	--: is_function(command.move_use_fsync, {  }, { OfSfdisk })
	function command.output(value) return made({ "--output", words.text(value) }, {  }) end
	--: is_function(command.output, { String }, { OfSfdisk })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfSfdisk })
	function command.sector_size(value) return made({ "--sector-size", words.text(value) }, {  }) end
	--: is_function(command.sector_size, { String }, { OfSfdisk })
	function command.unit(value) return made({ "--unit", words.text(value) }, {  }) end
	--: is_function(command.unit, { String }, { OfSfdisk })
	function command.label(value) return made({ "--label", words.text(value) }, {  }) end
	--: is_function(command.label, { String }, { OfSfdisk })
	function command.label_nested(value) return made({ "--label-nested", words.text(value) }, {  }) end
	--: is_function(command.label_nested, { String }, { OfSfdisk })
	function command.wipe(value) return made({ "--wipe", words.text(value) }, {  }) end
	--: is_function(command.wipe, { String }, { OfSfdisk })
	function command.wipe_partitions(value) return made({ "--wipe-partitions", words.text(value) }, {  }) end
	--: is_function(command.wipe_partitions, { String }, { OfSfdisk })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfSfdisk })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfSfdisk })
	M.itself = command
end

--: OfSfdiskDoes = { is = "sfdisk does", words = List(String), places = List(Place) }
--: extends(OfSfdiskDoes, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sfdisk does", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSfdiskDoes })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sfdisk", { "does" }, list)
	 end
	--: is_function(command.call, { List(OfSfdiskDoes) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSfdiskDoes })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSfdiskDoes })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSfdiskDoes })
	M.does = command
end

return M
