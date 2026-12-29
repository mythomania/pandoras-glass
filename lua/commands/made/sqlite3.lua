-- Made by lua/commands/from_manuals/typed.lua from sqlite3.help. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfSqlite3 = { is = "sqlite3", words = List(String), places = List(Place) }
--: extends(OfSqlite3, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "sqlite3", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfSqlite3 })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("sqlite3", {  }, list)
	 end
	--: is_function(command.call, { List(OfSqlite3) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfSqlite3 })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfSqlite3 })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfSqlite3 })
	function command.A(value) return made({ "-A", words.text(value) }, {  }) end
	--: is_function(command.A, { String }, { OfSqlite3 })
	function command.append() return made({ "-append" }, {}) end
	--: is_function(command.append, {  }, { OfSqlite3 })
	function command.ascii() return made({ "-ascii" }, {}) end
	--: is_function(command.ascii, {  }, { OfSqlite3 })
	function command.bail() return made({ "-bail" }, {}) end
	--: is_function(command.bail, {  }, { OfSqlite3 })
	function command.batch() return made({ "-batch" }, {}) end
	--: is_function(command.batch, {  }, { OfSqlite3 })
	function command.box() return made({ "-box" }, {}) end
	--: is_function(command.box, {  }, { OfSqlite3 })
	function command.cmd(value) return made({ "-cmd", words.text(value) }, {  }) end
	--: is_function(command.cmd, { String }, { OfSqlite3 })
	function command.cmdline_edit(value) return made({ "-cmdline-edit", words.text(value) }, {  }) end
	--: is_function(command.cmdline_edit, { String }, { OfSqlite3 })
	function command.column() return made({ "-column" }, {}) end
	--: is_function(command.column, {  }, { OfSqlite3 })
	function command.csv() return made({ "-csv" }, {}) end
	--: is_function(command.csv, {  }, { OfSqlite3 })
	function command.deserialize() return made({ "-deserialize" }, {}) end
	--: is_function(command.deserialize, {  }, { OfSqlite3 })
	function command.echo() return made({ "-echo" }, {}) end
	--: is_function(command.echo, {  }, { OfSqlite3 })
	function command.escape(value) return made({ "-escape", words.text(value) }, {  }) end
	--: is_function(command.escape, { String }, { OfSqlite3 })
	function command.init(value) return made({ "-init", value.path }, { value }) end
	--: is_function(command.init, { Place }, { OfSqlite3 })
	function command.header() return made({ "-header" }, {}) end
	--: is_function(command.header, {  }, { OfSqlite3 })
	function command.noheader() return made({ "-noheader" }, {}) end
	--: is_function(command.noheader, {  }, { OfSqlite3 })
	function command.help() return made({ "-help" }, {}) end
	--: is_function(command.help, {  }, { OfSqlite3 })
	function command.html() return made({ "-html" }, {}) end
	--: is_function(command.html, {  }, { OfSqlite3 })
	function command.ifexists() return made({ "-ifexists" }, {}) end
	--: is_function(command.ifexists, {  }, { OfSqlite3 })
	function command.interactive() return made({ "-interactive" }, {}) end
	--: is_function(command.interactive, {  }, { OfSqlite3 })
	function command.json() return made({ "-json" }, {}) end
	--: is_function(command.json, {  }, { OfSqlite3 })
	function command.line() return made({ "-line" }, {}) end
	--: is_function(command.line, {  }, { OfSqlite3 })
	function command.list() return made({ "-list" }, {}) end
	--: is_function(command.list, {  }, { OfSqlite3 })
	function command.lookaside(value, value_2) return made({ "-lookaside", words.text(value), words.number(value_2) }, {  }) end
	--: is_function(command.lookaside, { String, Number }, { OfSqlite3 })
	function command.markdown() return made({ "-markdown" }, {}) end
	--: is_function(command.markdown, {  }, { OfSqlite3 })
	function command.maxsize(value) return made({ "-maxsize", words.number(value) }, {  }) end
	--: is_function(command.maxsize, { Number }, { OfSqlite3 })
	function command.memtrace() return made({ "-memtrace" }, {}) end
	--: is_function(command.memtrace, {  }, { OfSqlite3 })
	function command.mmap(value) return made({ "-mmap", words.number(value) }, {  }) end
	--: is_function(command.mmap, { Number }, { OfSqlite3 })
	function command.newline(value) return made({ "-newline", words.text(value) }, {  }) end
	--: is_function(command.newline, { String }, { OfSqlite3 })
	function command.nofollow() return made({ "-nofollow" }, {}) end
	--: is_function(command.nofollow, {  }, { OfSqlite3 })
	function command.noinit() return made({ "-noinit" }, {}) end
	--: is_function(command.noinit, {  }, { OfSqlite3 })
	function command.nonce(value) return made({ "-nonce", words.text(value) }, {  }) end
	--: is_function(command.nonce, { String }, { OfSqlite3 })
	function command.no_rowid_in_view() return made({ "-no-rowid-in-view" }, {}) end
	--: is_function(command.no_rowid_in_view, {  }, { OfSqlite3 })
	function command.nullvalue(value) return made({ "-nullvalue", words.text(value) }, {  }) end
	--: is_function(command.nullvalue, { String }, { OfSqlite3 })
	function command.pagecache(value, value_2) return made({ "-pagecache", words.text(value), words.number(value_2) }, {  }) end
	--: is_function(command.pagecache, { String, Number }, { OfSqlite3 })
	function command.pcachetrace() return made({ "-pcachetrace" }, {}) end
	--: is_function(command.pcachetrace, {  }, { OfSqlite3 })
	function command.quote() return made({ "-quote" }, {}) end
	--: is_function(command.quote, {  }, { OfSqlite3 })
	function command.readonly() return made({ "-readonly" }, {}) end
	--: is_function(command.readonly, {  }, { OfSqlite3 })
	function command.safe() return made({ "-safe" }, {}) end
	--: is_function(command.safe, {  }, { OfSqlite3 })
	function command.screenwidth(value) return made({ "-screenwidth", words.number(value) }, {  }) end
	--: is_function(command.screenwidth, { Number }, { OfSqlite3 })
	function command.separator(value) return made({ "-separator", words.text(value) }, {  }) end
	--: is_function(command.separator, { String }, { OfSqlite3 })
	function command.stats() return made({ "-stats" }, {}) end
	--: is_function(command.stats, {  }, { OfSqlite3 })
	function command.table() return made({ "-table" }, {}) end
	--: is_function(command.table, {  }, { OfSqlite3 })
	function command.tabs() return made({ "-tabs" }, {}) end
	--: is_function(command.tabs, {  }, { OfSqlite3 })
	function command.unsafe_testing() return made({ "-unsafe-testing" }, {}) end
	--: is_function(command.unsafe_testing, {  }, { OfSqlite3 })
	function command.version() return made({ "-version" }, {}) end
	--: is_function(command.version, {  }, { OfSqlite3 })
	function command.vfs(value) return made({ "-vfs", words.text(value) }, {  }) end
	--: is_function(command.vfs, { String }, { OfSqlite3 })
	function command.vfstrace() return made({ "-vfstrace" }, {}) end
	--: is_function(command.vfstrace, {  }, { OfSqlite3 })
	function command.zip() return made({ "-zip" }, {}) end
	--: is_function(command.zip, {  }, { OfSqlite3 })
	M.itself = command
end

return M
