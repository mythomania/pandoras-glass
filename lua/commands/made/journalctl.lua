-- Made by lua/commands/from_manuals/typed.lua from journalctl.1. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfJournalctl = { is = "journalctl", words = List(String), places = List(Place) }
--: extends(OfJournalctl, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "journalctl", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfJournalctl })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("journalctl", {  }, list)
	 end
	--: is_function(command.call, { List(OfJournalctl) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfJournalctl })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfJournalctl })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfJournalctl })
	function command.system() return made({ "--system" }, {}) end
	--: is_function(command.system, {  }, { OfJournalctl })
	function command.user() return made({ "--user" }, {}) end
	--: is_function(command.user, {  }, { OfJournalctl })
	function command.machine(value) return made({ "--machine=" .. words.text(value) }, {  }) end
	--: is_function(command.machine, { String }, { OfJournalctl })
	function command.merge() return made({ "--merge" }, {}) end
	--: is_function(command.merge, {  }, { OfJournalctl })
	function command.directory(value) return made({ "--directory=" .. value.path }, { value }) end
	--: is_function(command.directory, { Place }, { OfJournalctl })
	function command.file(value) return made({ "--file=" .. words.text(value) }, {  }) end
	--: is_function(command.file, { String }, { OfJournalctl })
	function command.root(value) return made({ "--root=" .. words.text(value) }, {  }) end
	--: is_function(command.root, { String }, { OfJournalctl })
	function command.image(value) return made({ "--image=" .. words.text(value) }, {  }) end
	--: is_function(command.image, { String }, { OfJournalctl })
	function command.image_policy(value) return made({ "--image-policy=" .. words.text(value) }, {  }) end
	--: is_function(command.image_policy, { String }, { OfJournalctl })
	function command.namespace(value) return made({ "--namespace=" .. words.text(value) }, {  }) end
	--: is_function(command.namespace, { String }, { OfJournalctl })
	function command.since(value) return made({ "--since=" .. words.text(value) }, {  }) end
	--: is_function(command.since, { String }, { OfJournalctl })
	function command.until_(value) return made({ "--until=" .. words.text(value) }, {  }) end
	--: is_function(command.until_, { String }, { OfJournalctl })
	function command.cursor(value) return made({ "--cursor=" .. words.text(value) }, {  }) end
	--: is_function(command.cursor, { String }, { OfJournalctl })
	function command.after_cursor(value) return made({ "--after-cursor=" .. words.text(value) }, {  }) end
	--: is_function(command.after_cursor, { String }, { OfJournalctl })
	function command.cursor_file(value) return made({ "--cursor-file=" .. value.path }, { value }) end
	--: is_function(command.cursor_file, { Place }, { OfJournalctl })
	function command.boot(value) if value then return made({ "--boot=" .. words.text(value) }, {  }) end return made({ "--boot" }, {}) end
	--: is_function(command.boot, { Optional(String) }, { OfJournalctl })
	function command.unit(value) return made({ "--unit=" .. words.text(value) }, {  }) end
	--: is_function(command.unit, { String }, { OfJournalctl })
	function command.user_unit(value) return made({ "--user-unit=" .. words.text(value) }, {  }) end
	--: is_function(command.user_unit, { String }, { OfJournalctl })
	function command.invocation(value) return made({ "--invocation=" .. words.text(value) }, {  }) end
	--: is_function(command.invocation, { String }, { OfJournalctl })
	function command.identifier(value) return made({ "--identifier=" .. words.text(value) }, {  }) end
	--: is_function(command.identifier, { String }, { OfJournalctl })
	function command.exclude_identifier(value) return made({ "--exclude-identifier=" .. words.text(value) }, {  }) end
	--: is_function(command.exclude_identifier, { String }, { OfJournalctl })
	function command.priority(value) return made({ "--priority=" .. words.text(value) }, {  }) end
	--: is_function(command.priority, { String }, { OfJournalctl })
	function command.facility(value) return made({ "--facility=" .. words.text(value) }, {  }) end
	--: is_function(command.facility, { String }, { OfJournalctl })
	function command.grep(value) return made({ "--grep=" .. words.text(value) }, {  }) end
	--: is_function(command.grep, { String }, { OfJournalctl })
	function command.case_sensitive(value) if value then return made({ "--case-sensitive=" .. words.text(value) }, {  }) end return made({ "--case-sensitive" }, {}) end
	--: is_function(command.case_sensitive, { Optional(String) }, { OfJournalctl })
	function command.dmesg() return made({ "--dmesg" }, {}) end
	--: is_function(command.dmesg, {  }, { OfJournalctl })
	function command.output(value) return made({ "--output=" .. words.text(value) }, {  }) end
	--: is_function(command.output, { String }, { OfJournalctl })
	function command.truncate_newline() return made({ "--truncate-newline" }, {}) end
	--: is_function(command.truncate_newline, {  }, { OfJournalctl })
	function command.output_fields(value) return made({ "--output-fields=" .. words.text(value) }, {  }) end
	--: is_function(command.output_fields, { String }, { OfJournalctl })
	function command.lines(value) return made({ "--lines=" .. words.text(value) }, {  }) end
	--: is_function(command.lines, { String }, { OfJournalctl })
	function command.reverse() return made({ "--reverse" }, {}) end
	--: is_function(command.reverse, {  }, { OfJournalctl })
	function command.show_cursor() return made({ "--show-cursor" }, {}) end
	--: is_function(command.show_cursor, {  }, { OfJournalctl })
	function command.utc() return made({ "--utc" }, {}) end
	--: is_function(command.utc, {  }, { OfJournalctl })
	function command.catalog() return made({ "--catalog" }, {}) end
	--: is_function(command.catalog, {  }, { OfJournalctl })
	function command.no_hostname() return made({ "--no-hostname" }, {}) end
	--: is_function(command.no_hostname, {  }, { OfJournalctl })
	function command.no_full() return made({ "--no-full" }, {}) end
	--: is_function(command.no_full, {  }, { OfJournalctl })
	function command.full() return made({ "--full" }, {}) end
	--: is_function(command.full, {  }, { OfJournalctl })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfJournalctl })
	function command.follow() return made({ "--follow" }, {}) end
	--: is_function(command.follow, {  }, { OfJournalctl })
	function command.no_tail() return made({ "--no-tail" }, {}) end
	--: is_function(command.no_tail, {  }, { OfJournalctl })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfJournalctl })
	function command.synchronize_on_exit(value) return made({ "--synchronize-on-exit=" .. words.text(value) }, {  }) end
	--: is_function(command.synchronize_on_exit, { String }, { OfJournalctl })
	function command.no_pager() return made({ "--no-pager" }, {}) end
	--: is_function(command.no_pager, {  }, { OfJournalctl })
	function command.pager_end() return made({ "--pager-end" }, {}) end
	--: is_function(command.pager_end, {  }, { OfJournalctl })
	function command.interval(value) return made({ "--interval=" .. words.text(value) }, {  }) end
	--: is_function(command.interval, { String }, { OfJournalctl })
	function command.verify_key(value) return made({ "--verify-key=" .. words.text(value) }, {  }) end
	--: is_function(command.verify_key, { String }, { OfJournalctl })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfJournalctl })
	function command.fields() return made({ "--fields" }, {}) end
	--: is_function(command.fields, {  }, { OfJournalctl })
	function command.field(value) return made({ "--field=" .. words.text(value) }, {  }) end
	--: is_function(command.field, { String }, { OfJournalctl })
	function command.list_boots() return made({ "--list-boots" }, {}) end
	--: is_function(command.list_boots, {  }, { OfJournalctl })
	function command.list_invocations() return made({ "--list-invocations" }, {}) end
	--: is_function(command.list_invocations, {  }, { OfJournalctl })
	function command.disk_usage() return made({ "--disk-usage" }, {}) end
	--: is_function(command.disk_usage, {  }, { OfJournalctl })
	function command.vacuum_size(value) return made({ "--vacuum-size=" .. words.text(value) }, {  }) end
	--: is_function(command.vacuum_size, { String }, { OfJournalctl })
	function command.vacuum_time(value) return made({ "--vacuum-time=" .. words.text(value) }, {  }) end
	--: is_function(command.vacuum_time, { String }, { OfJournalctl })
	function command.vacuum_files(value) return made({ "--vacuum-files=" .. words.text(value) }, {  }) end
	--: is_function(command.vacuum_files, { String }, { OfJournalctl })
	function command.verify() return made({ "--verify" }, {}) end
	--: is_function(command.verify, {  }, { OfJournalctl })
	function command.sync() return made({ "--sync" }, {}) end
	--: is_function(command.sync, {  }, { OfJournalctl })
	function command.relinquish_var() return made({ "--relinquish-var" }, {}) end
	--: is_function(command.relinquish_var, {  }, { OfJournalctl })
	function command.smart_relinquish_var() return made({ "--smart-relinquish-var" }, {}) end
	--: is_function(command.smart_relinquish_var, {  }, { OfJournalctl })
	function command.flush() return made({ "--flush" }, {}) end
	--: is_function(command.flush, {  }, { OfJournalctl })
	function command.rotate() return made({ "--rotate" }, {}) end
	--: is_function(command.rotate, {  }, { OfJournalctl })
	function command.header() return made({ "--header" }, {}) end
	--: is_function(command.header, {  }, { OfJournalctl })
	function command.list_catalog(value) if value then return made({ "--list-catalog", words.text(value) }, {  }) end return made({ "--list-catalog" }, {}) end
	--: is_function(command.list_catalog, { Optional(String) }, { OfJournalctl })
	function command.dump_catalog(value) if value then return made({ "--dump-catalog", words.text(value) }, {  }) end return made({ "--dump-catalog" }, {}) end
	--: is_function(command.dump_catalog, { Optional(String) }, { OfJournalctl })
	function command.update_catalog() return made({ "--update-catalog" }, {}) end
	--: is_function(command.update_catalog, {  }, { OfJournalctl })
	function command.setup_keys() return made({ "--setup-keys" }, {}) end
	--: is_function(command.setup_keys, {  }, { OfJournalctl })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfJournalctl })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfJournalctl })
	M.itself = command
end

return M
