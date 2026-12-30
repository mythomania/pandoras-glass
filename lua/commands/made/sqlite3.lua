-- Made by lua/commands/from_manuals/write_lua.lua from sqlite3.help. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfSqlite3 = { is = "sqlite3", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfSqlite3, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfSqlite3)
		return { is = "sqlite3", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfSqlite3))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("sqlite3", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfSqlite3)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfSqlite3)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfSqlite3)
		return made({ words.checked_text(value) }, {})
	end
	function command.A(value)
		--: is(value, String)
		--: returns(OfSqlite3)
		return made({ "-A", words.checked_text(value) }, {  })
	end
	function command.append()
		--: returns(OfSqlite3)
		return made({ "-append" }, {})
	end
	function command.ascii()
		--: returns(OfSqlite3)
		return made({ "-ascii" }, {})
	end
	function command.bail()
		--: returns(OfSqlite3)
		return made({ "-bail" }, {})
	end
	function command.batch()
		--: returns(OfSqlite3)
		return made({ "-batch" }, {})
	end
	function command.box()
		--: returns(OfSqlite3)
		return made({ "-box" }, {})
	end
	function command.cmd(value)
		--: is(value, String)
		--: returns(OfSqlite3)
		return made({ "-cmd", words.checked_text(value) }, {  })
	end
	function command.cmdline_edit(value)
		--: is(value, String)
		--: returns(OfSqlite3)
		return made({ "-cmdline-edit", words.checked_text(value) }, {  })
	end
	function command.column()
		--: returns(OfSqlite3)
		return made({ "-column" }, {})
	end
	function command.csv()
		--: returns(OfSqlite3)
		return made({ "-csv" }, {})
	end
	function command.deserialize()
		--: returns(OfSqlite3)
		return made({ "-deserialize" }, {})
	end
	function command.echo()
		--: returns(OfSqlite3)
		return made({ "-echo" }, {})
	end
	function command.escape(value)
		--: is(value, String)
		--: returns(OfSqlite3)
		return made({ "-escape", words.checked_text(value) }, {  })
	end
	function command.init(value)
		--: is(value, Place)
		--: returns(OfSqlite3)
		return made({ "-init", value.path }, { value })
	end
	function command.header()
		--: returns(OfSqlite3)
		return made({ "-header" }, {})
	end
	function command.noheader()
		--: returns(OfSqlite3)
		return made({ "-noheader" }, {})
	end
	function command.help()
		--: returns(OfSqlite3)
		return made({ "-help" }, {})
	end
	function command.html()
		--: returns(OfSqlite3)
		return made({ "-html" }, {})
	end
	function command.ifexists()
		--: returns(OfSqlite3)
		return made({ "-ifexists" }, {})
	end
	function command.interactive()
		--: returns(OfSqlite3)
		return made({ "-interactive" }, {})
	end
	function command.json()
		--: returns(OfSqlite3)
		return made({ "-json" }, {})
	end
	function command.line()
		--: returns(OfSqlite3)
		return made({ "-line" }, {})
	end
	function command.list()
		--: returns(OfSqlite3)
		return made({ "-list" }, {})
	end
	function command.lookaside(value, value_2)
		--: is(value, String); is(value_2, Number)
		--: returns(OfSqlite3)
		return made({ "-lookaside", words.checked_text(value), words.text_from_number(value_2) }, {  })
	end
	function command.markdown()
		--: returns(OfSqlite3)
		return made({ "-markdown" }, {})
	end
	function command.maxsize(value)
		--: is(value, Number)
		--: returns(OfSqlite3)
		return made({ "-maxsize", words.text_from_number(value) }, {  })
	end
	function command.memtrace()
		--: returns(OfSqlite3)
		return made({ "-memtrace" }, {})
	end
	function command.mmap(value)
		--: is(value, Number)
		--: returns(OfSqlite3)
		return made({ "-mmap", words.text_from_number(value) }, {  })
	end
	function command.newline(value)
		--: is(value, String)
		--: returns(OfSqlite3)
		return made({ "-newline", words.checked_text(value) }, {  })
	end
	function command.nofollow()
		--: returns(OfSqlite3)
		return made({ "-nofollow" }, {})
	end
	function command.noinit()
		--: returns(OfSqlite3)
		return made({ "-noinit" }, {})
	end
	function command.nonce(value)
		--: is(value, String)
		--: returns(OfSqlite3)
		return made({ "-nonce", words.checked_text(value) }, {  })
	end
	function command.no_rowid_in_view()
		--: returns(OfSqlite3)
		return made({ "-no-rowid-in-view" }, {})
	end
	function command.nullvalue(value)
		--: is(value, String)
		--: returns(OfSqlite3)
		return made({ "-nullvalue", words.checked_text(value) }, {  })
	end
	function command.pagecache(value, value_2)
		--: is(value, String); is(value_2, Number)
		--: returns(OfSqlite3)
		return made({ "-pagecache", words.checked_text(value), words.text_from_number(value_2) }, {  })
	end
	function command.pcachetrace()
		--: returns(OfSqlite3)
		return made({ "-pcachetrace" }, {})
	end
	function command.quote()
		--: returns(OfSqlite3)
		return made({ "-quote" }, {})
	end
	function command.readonly()
		--: returns(OfSqlite3)
		return made({ "-readonly" }, {})
	end
	function command.safe()
		--: returns(OfSqlite3)
		return made({ "-safe" }, {})
	end
	function command.screenwidth(value)
		--: is(value, Number)
		--: returns(OfSqlite3)
		return made({ "-screenwidth", words.text_from_number(value) }, {  })
	end
	function command.separator(value)
		--: is(value, String)
		--: returns(OfSqlite3)
		return made({ "-separator", words.checked_text(value) }, {  })
	end
	function command.stats()
		--: returns(OfSqlite3)
		return made({ "-stats" }, {})
	end
	function command.table()
		--: returns(OfSqlite3)
		return made({ "-table" }, {})
	end
	function command.tabs()
		--: returns(OfSqlite3)
		return made({ "-tabs" }, {})
	end
	function command.unsafe_testing()
		--: returns(OfSqlite3)
		return made({ "-unsafe-testing" }, {})
	end
	function command.version()
		--: returns(OfSqlite3)
		return made({ "-version" }, {})
	end
	function command.vfs(value)
		--: is(value, String)
		--: returns(OfSqlite3)
		return made({ "-vfs", words.checked_text(value) }, {  })
	end
	function command.vfstrace()
		--: returns(OfSqlite3)
		return made({ "-vfstrace" }, {})
	end
	function command.zip()
		--: returns(OfSqlite3)
		return made({ "-zip" }, {})
	end
	M.itself = command
end

return M
