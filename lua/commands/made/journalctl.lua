-- Made by lua/commands/from_manuals/write_lua.lua from journalctl.1. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfJournalctl = { is = "journalctl", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfJournalctl, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfJournalctl)
		return { is = "journalctl", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfJournalctl))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("journalctl", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfJournalctl)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfJournalctl)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfJournalctl)
		return made({ words.checked_text(value) }, {})
	end
	function command.system()
		--: returns(OfJournalctl)
		return made({ "--system" }, {})
	end
	function command.user()
		--: returns(OfJournalctl)
		return made({ "--user" }, {})
	end
	function command.machine(value)
		--: is(value, String)
		--: returns(OfJournalctl)
		return made({ "--machine=" .. words.checked_text(value) }, {  })
	end
	function command.merge()
		--: returns(OfJournalctl)
		return made({ "--merge" }, {})
	end
	function command.directory(value)
		--: is(value, Place)
		--: returns(OfJournalctl)
		return made({ "--directory=" .. value.path }, { value })
	end
	function command.file(value)
		--: is(value, String)
		--: returns(OfJournalctl)
		return made({ "--file=" .. words.checked_text(value) }, {  })
	end
	function command.root(value)
		--: is(value, String)
		--: returns(OfJournalctl)
		return made({ "--root=" .. words.checked_text(value) }, {  })
	end
	function command.image(value)
		--: is(value, String)
		--: returns(OfJournalctl)
		return made({ "--image=" .. words.checked_text(value) }, {  })
	end
	function command.image_policy(value)
		--: is(value, String)
		--: returns(OfJournalctl)
		return made({ "--image-policy=" .. words.checked_text(value) }, {  })
	end
	function command.namespace(value)
		--: is(value, String)
		--: returns(OfJournalctl)
		return made({ "--namespace=" .. words.checked_text(value) }, {  })
	end
	function command.since(value)
		--: is(value, String)
		--: returns(OfJournalctl)
		return made({ "--since=" .. words.checked_text(value) }, {  })
	end
	function command.until_(value)
		--: is(value, String)
		--: returns(OfJournalctl)
		return made({ "--until=" .. words.checked_text(value) }, {  })
	end
	function command.cursor(value)
		--: is(value, String)
		--: returns(OfJournalctl)
		return made({ "--cursor=" .. words.checked_text(value) }, {  })
	end
	function command.after_cursor(value)
		--: is(value, String)
		--: returns(OfJournalctl)
		return made({ "--after-cursor=" .. words.checked_text(value) }, {  })
	end
	function command.cursor_file(value)
		--: is(value, Place)
		--: returns(OfJournalctl)
		return made({ "--cursor-file=" .. value.path }, { value })
	end
	function command.boot(value)
		--: is(value, Optional(String))
		--: returns(OfJournalctl)
		if value then return made({ "--boot=" .. words.checked_text(value) }, {  }) end return made({ "--boot" }, {})
	end
	function command.unit(value)
		--: is(value, String)
		--: returns(OfJournalctl)
		return made({ "--unit=" .. words.checked_text(value) }, {  })
	end
	function command.user_unit(value)
		--: is(value, String)
		--: returns(OfJournalctl)
		return made({ "--user-unit=" .. words.checked_text(value) }, {  })
	end
	function command.invocation(value)
		--: is(value, String)
		--: returns(OfJournalctl)
		return made({ "--invocation=" .. words.checked_text(value) }, {  })
	end
	function command.identifier(value)
		--: is(value, String)
		--: returns(OfJournalctl)
		return made({ "--identifier=" .. words.checked_text(value) }, {  })
	end
	function command.exclude_identifier(value)
		--: is(value, String)
		--: returns(OfJournalctl)
		return made({ "--exclude-identifier=" .. words.checked_text(value) }, {  })
	end
	function command.priority(value)
		--: is(value, String)
		--: returns(OfJournalctl)
		return made({ "--priority=" .. words.checked_text(value) }, {  })
	end
	function command.facility(value)
		--: is(value, String)
		--: returns(OfJournalctl)
		return made({ "--facility=" .. words.checked_text(value) }, {  })
	end
	function command.grep(value)
		--: is(value, String)
		--: returns(OfJournalctl)
		return made({ "--grep=" .. words.checked_text(value) }, {  })
	end
	function command.case_sensitive(value)
		--: is(value, Optional(String))
		--: returns(OfJournalctl)
		if value then return made({ "--case-sensitive=" .. words.checked_text(value) }, {  }) end return made({ "--case-sensitive" }, {})
	end
	function command.dmesg()
		--: returns(OfJournalctl)
		return made({ "--dmesg" }, {})
	end
	function command.output(value)
		--: is(value, String)
		--: returns(OfJournalctl)
		return made({ "--output=" .. words.checked_text(value) }, {  })
	end
	function command.truncate_newline()
		--: returns(OfJournalctl)
		return made({ "--truncate-newline" }, {})
	end
	function command.output_fields(value)
		--: is(value, String)
		--: returns(OfJournalctl)
		return made({ "--output-fields=" .. words.checked_text(value) }, {  })
	end
	function command.lines(value)
		--: is(value, String)
		--: returns(OfJournalctl)
		return made({ "--lines=" .. words.checked_text(value) }, {  })
	end
	function command.reverse()
		--: returns(OfJournalctl)
		return made({ "--reverse" }, {})
	end
	function command.show_cursor()
		--: returns(OfJournalctl)
		return made({ "--show-cursor" }, {})
	end
	function command.utc()
		--: returns(OfJournalctl)
		return made({ "--utc" }, {})
	end
	function command.catalog()
		--: returns(OfJournalctl)
		return made({ "--catalog" }, {})
	end
	function command.no_hostname()
		--: returns(OfJournalctl)
		return made({ "--no-hostname" }, {})
	end
	function command.no_full()
		--: returns(OfJournalctl)
		return made({ "--no-full" }, {})
	end
	function command.full()
		--: returns(OfJournalctl)
		return made({ "--full" }, {})
	end
	function command.all()
		--: returns(OfJournalctl)
		return made({ "--all" }, {})
	end
	function command.follow()
		--: returns(OfJournalctl)
		return made({ "--follow" }, {})
	end
	function command.no_tail()
		--: returns(OfJournalctl)
		return made({ "--no-tail" }, {})
	end
	function command.quiet()
		--: returns(OfJournalctl)
		return made({ "--quiet" }, {})
	end
	function command.synchronize_on_exit(value)
		--: is(value, String)
		--: returns(OfJournalctl)
		return made({ "--synchronize-on-exit=" .. words.checked_text(value) }, {  })
	end
	function command.no_pager()
		--: returns(OfJournalctl)
		return made({ "--no-pager" }, {})
	end
	function command.pager_end()
		--: returns(OfJournalctl)
		return made({ "--pager-end" }, {})
	end
	function command.interval(value)
		--: is(value, String)
		--: returns(OfJournalctl)
		return made({ "--interval=" .. words.checked_text(value) }, {  })
	end
	function command.verify_key(value)
		--: is(value, String)
		--: returns(OfJournalctl)
		return made({ "--verify-key=" .. words.checked_text(value) }, {  })
	end
	function command.force()
		--: returns(OfJournalctl)
		return made({ "--force" }, {})
	end
	function command.fields()
		--: returns(OfJournalctl)
		return made({ "--fields" }, {})
	end
	function command.field(value)
		--: is(value, String)
		--: returns(OfJournalctl)
		return made({ "--field=" .. words.checked_text(value) }, {  })
	end
	function command.list_boots()
		--: returns(OfJournalctl)
		return made({ "--list-boots" }, {})
	end
	function command.list_invocations()
		--: returns(OfJournalctl)
		return made({ "--list-invocations" }, {})
	end
	function command.disk_usage()
		--: returns(OfJournalctl)
		return made({ "--disk-usage" }, {})
	end
	function command.vacuum_size(value)
		--: is(value, String)
		--: returns(OfJournalctl)
		return made({ "--vacuum-size=" .. words.checked_text(value) }, {  })
	end
	function command.vacuum_time(value)
		--: is(value, String)
		--: returns(OfJournalctl)
		return made({ "--vacuum-time=" .. words.checked_text(value) }, {  })
	end
	function command.vacuum_files(value)
		--: is(value, String)
		--: returns(OfJournalctl)
		return made({ "--vacuum-files=" .. words.checked_text(value) }, {  })
	end
	function command.verify()
		--: returns(OfJournalctl)
		return made({ "--verify" }, {})
	end
	function command.sync()
		--: returns(OfJournalctl)
		return made({ "--sync" }, {})
	end
	function command.relinquish_var()
		--: returns(OfJournalctl)
		return made({ "--relinquish-var" }, {})
	end
	function command.smart_relinquish_var()
		--: returns(OfJournalctl)
		return made({ "--smart-relinquish-var" }, {})
	end
	function command.flush()
		--: returns(OfJournalctl)
		return made({ "--flush" }, {})
	end
	function command.rotate()
		--: returns(OfJournalctl)
		return made({ "--rotate" }, {})
	end
	function command.header()
		--: returns(OfJournalctl)
		return made({ "--header" }, {})
	end
	function command.list_catalog(value)
		--: is(value, Optional(String))
		--: returns(OfJournalctl)
		if value then return made({ "--list-catalog", words.checked_text(value) }, {  }) end return made({ "--list-catalog" }, {})
	end
	function command.dump_catalog(value)
		--: is(value, Optional(String))
		--: returns(OfJournalctl)
		if value then return made({ "--dump-catalog", words.checked_text(value) }, {  }) end return made({ "--dump-catalog" }, {})
	end
	function command.update_catalog()
		--: returns(OfJournalctl)
		return made({ "--update-catalog" }, {})
	end
	function command.setup_keys()
		--: returns(OfJournalctl)
		return made({ "--setup-keys" }, {})
	end
	function command.help()
		--: returns(OfJournalctl)
		return made({ "--help" }, {})
	end
	function command.version()
		--: returns(OfJournalctl)
		return made({ "--version" }, {})
	end
	M.itself = command
end

return M
