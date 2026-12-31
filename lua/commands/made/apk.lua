-- Made by lua/commands/from_manuals/write_lua.lua from 28 sources, apk.8 to apk-version.8. Change that or its sources, not this.
local words = require("commands.argument_list")
local places = require("commands.path_capabilities")

--: local Place = places.PathCapability
--: local Call = words.Call
local M = {}

--: OfApk = { is = "apk", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfApk, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfApk)
		return { is = "apk", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfApk))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("apk", {  }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfApk)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfApk)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfApk)
		return made({ words.checked_text(value) }, {})
	end
	function command.allow_untrusted()
		--: returns(OfApk)
		return made({ "--allow-untrusted" }, {})
	end
	function command.arch(value)
		--: is(value, String)
		--: returns(OfApk)
		return made({ "--arch", words.checked_text(value) }, {  })
	end
	function command.cache(value)
		--: is(value, Optional(String))
		--: returns(OfApk)
		if value then return made({ "--cache=" .. words.checked_text(value) }, {  }) end return made({ "--cache" }, {})
	end
	function command.cache_dir(value)
		--: is(value, String)
		--: returns(OfApk)
		return made({ "--cache-dir", words.checked_text(value) }, {  })
	end
	function command.cache_max_age(value)
		--: is(value, String)
		--: returns(OfApk)
		return made({ "--cache-max-age", words.checked_text(value) }, {  })
	end
	function command.cache_packages(value)
		--: is(value, Optional(String))
		--: returns(OfApk)
		if value then return made({ "--cache-packages=" .. words.checked_text(value) }, {  }) end return made({ "--cache-packages" }, {})
	end
	function command.cache_predownload(value)
		--: is(value, Optional(String))
		--: returns(OfApk)
		if value then return made({ "--cache-predownload=" .. words.checked_text(value) }, {  }) end return made({ "--cache-predownload" }, {})
	end
	function command.check_certificate(value)
		--: is(value, Optional(String))
		--: returns(OfApk)
		if value then return made({ "--check-certificate=" .. words.checked_text(value) }, {  }) end return made({ "--check-certificate" }, {})
	end
	function command.force()
		--: returns(OfApk)
		return made({ "--force" }, {})
	end
	function command.force_binary_stdout()
		--: returns(OfApk)
		return made({ "--force-binary-stdout" }, {})
	end
	function command.force_broken_world()
		--: returns(OfApk)
		return made({ "--force-broken-world" }, {})
	end
	function command.force_missing_repositories()
		--: returns(OfApk)
		return made({ "--force-missing-repositories" }, {})
	end
	function command.force_no_chroot()
		--: returns(OfApk)
		return made({ "--force-no-chroot" }, {})
	end
	function command.force_non_repository()
		--: returns(OfApk)
		return made({ "--force-non-repository" }, {})
	end
	function command.force_old_apk()
		--: returns(OfApk)
		return made({ "--force-old-apk" }, {})
	end
	function command.force_overwrite()
		--: returns(OfApk)
		return made({ "--force-overwrite" }, {})
	end
	function command.force_refresh()
		--: returns(OfApk)
		return made({ "--force-refresh" }, {})
	end
	function command.help()
		--: returns(OfApk)
		return made({ "--help" }, {})
	end
	function command.interactive(value)
		--: is(value, Optional(String))
		--: returns(OfApk)
		if value then return made({ "--interactive=" .. words.checked_text(value) }, {  }) end return made({ "--interactive" }, {})
	end
	function command.keys_dir(value)
		--: is(value, String)
		--: returns(OfApk)
		return made({ "--keys-dir", words.checked_text(value) }, {  })
	end
	function command.legacy_info(value)
		--: is(value, Optional(String))
		--: returns(OfApk)
		if value then return made({ "--legacy-info=" .. words.checked_text(value) }, {  }) end return made({ "--legacy-info" }, {})
	end
	function command.logfile(value)
		--: is(value, Optional(String))
		--: returns(OfApk)
		if value then return made({ "--logfile=" .. words.checked_text(value) }, {  }) end return made({ "--logfile" }, {})
	end
	function command.network(value)
		--: is(value, Optional(String))
		--: returns(OfApk)
		if value then return made({ "--network=" .. words.checked_text(value) }, {  }) end return made({ "--network" }, {})
	end
	function command.preserve_env(value)
		--: is(value, Optional(String))
		--: returns(OfApk)
		if value then return made({ "--preserve-env=" .. words.checked_text(value) }, {  }) end return made({ "--preserve-env" }, {})
	end
	function command.pretty_print(value)
		--: is(value, Optional(String))
		--: returns(OfApk)
		if value then return made({ "--pretty-print=" .. words.checked_text(value) }, {  }) end return made({ "--pretty-print" }, {})
	end
	function command.preupgrade_depends(value)
		--: is(value, String)
		--: returns(OfApk)
		return made({ "--preupgrade-depends", words.checked_text(value) }, {  })
	end
	function command.print_arch()
		--: returns(OfApk)
		return made({ "--print-arch" }, {})
	end
	function command.progress(value)
		--: is(value, Optional(String))
		--: returns(OfApk)
		if value then return made({ "--progress=" .. words.checked_text(value) }, {  }) end return made({ "--progress" }, {})
	end
	function command.progress_fd(value)
		--: is(value, String)
		--: returns(OfApk)
		return made({ "--progress-fd", words.checked_text(value) }, {  })
	end
	function command.purge(value)
		--: is(value, Optional(String))
		--: returns(OfApk)
		if value then return made({ "--purge=" .. words.checked_text(value) }, {  }) end return made({ "--purge" }, {})
	end
	function command.quiet()
		--: returns(OfApk)
		return made({ "--quiet" }, {})
	end
	function command.repositories_file(value)
		--: is(value, String)
		--: returns(OfApk)
		return made({ "--repositories-file", words.checked_text(value) }, {  })
	end
	function command.repository(value)
		--: is(value, String)
		--: returns(OfApk)
		return made({ "--repository", words.checked_text(value) }, {  })
	end
	function command.repository_config(value)
		--: is(value, String)
		--: returns(OfApk)
		return made({ "--repository-config", words.checked_text(value) }, {  })
	end
	function command.root(value)
		--: is(value, String)
		--: returns(OfApk)
		return made({ "--root", words.checked_text(value) }, {  })
	end
	function command.root_tmpfs(value)
		--: is(value, Optional(String))
		--: returns(OfApk)
		if value then return made({ "--root-tmpfs=" .. words.checked_text(value) }, {  }) end return made({ "--root-tmpfs" }, {})
	end
	function command.sync(value)
		--: is(value, Optional(String))
		--: returns(OfApk)
		if value then return made({ "--sync=" .. words.checked_text(value) }, {  }) end return made({ "--sync" }, {})
	end
	function command.timeout(value)
		--: is(value, String)
		--: returns(OfApk)
		return made({ "--timeout", words.checked_text(value) }, {  })
	end
	function command.update_cache()
		--: returns(OfApk)
		return made({ "--update-cache" }, {})
	end
	function command.uvol_manager(value)
		--: is(value, String)
		--: returns(OfApk)
		return made({ "--uvol-manager", words.checked_text(value) }, {  })
	end
	function command.verbose()
		--: returns(OfApk)
		return made({ "--verbose" }, {})
	end
	function command.version()
		--: returns(OfApk)
		return made({ "--version" }, {})
	end
	function command.wait(value)
		--: is(value, String)
		--: returns(OfApk)
		return made({ "--wait", words.checked_text(value) }, {  })
	end
	function command.clean_protected(value)
		--: is(value, Optional(String))
		--: returns(OfApk)
		if value then return made({ "--clean-protected=" .. words.checked_text(value) }, {  }) end return made({ "--clean-protected" }, {})
	end
	function command.commit_hooks(value)
		--: is(value, Optional(String))
		--: returns(OfApk)
		if value then return made({ "--commit-hooks=" .. words.checked_text(value) }, {  }) end return made({ "--commit-hooks" }, {})
	end
	function command.initramfs_diskless_boot()
		--: returns(OfApk)
		return made({ "--initramfs-diskless-boot" }, {})
	end
	function command.overlay_from_stdin()
		--: returns(OfApk)
		return made({ "--overlay-from-stdin" }, {})
	end
	function command.scripts(value)
		--: is(value, Optional(String))
		--: returns(OfApk)
		if value then return made({ "--scripts=" .. words.checked_text(value) }, {  }) end return made({ "--scripts" }, {})
	end
	function command.simulate(value)
		--: is(value, Optional(String))
		--: returns(OfApk)
		if value then return made({ "--simulate=" .. words.checked_text(value) }, {  }) end return made({ "--simulate" }, {})
	end
	function command.compression(value)
		--: is(value, String)
		--: returns(OfApk)
		return made({ "--compression", words.checked_text(value) }, {  })
	end
	function command.sign_key(value)
		--: is(value, String)
		--: returns(OfApk)
		return made({ "--sign-key", words.checked_text(value) }, {  })
	end
	M.itself = command
end

--: OfApkAdbdump = { is = "apk adbdump", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfApkAdbdump, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfApkAdbdump)
		return { is = "apk adbdump", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfApkAdbdump))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("apk", { "adbdump" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfApkAdbdump)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfApkAdbdump)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfApkAdbdump)
		return made({ words.checked_text(value) }, {})
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfApkAdbdump)
		return made({ "--format", words.checked_text(value) }, {  })
	end
	M.adbdump = command
end

--: OfApkAdbgen = { is = "apk adbgen", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfApkAdbgen, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfApkAdbgen)
		return { is = "apk adbgen", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfApkAdbgen))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("apk", { "adbgen" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfApkAdbgen)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfApkAdbgen)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfApkAdbgen)
		return made({ words.checked_text(value) }, {})
	end
	M.adbgen = command
end

--: OfApkAdbsign = { is = "apk adbsign", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfApkAdbsign, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfApkAdbsign)
		return { is = "apk adbsign", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfApkAdbsign))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("apk", { "adbsign" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfApkAdbsign)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfApkAdbsign)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfApkAdbsign)
		return made({ words.checked_text(value) }, {})
	end
	function command.reset_signatures()
		--: returns(OfApkAdbsign)
		return made({ "--reset-signatures" }, {})
	end
	M.adbsign = command
end

--: OfApkAdd = { is = "apk add", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfApkAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfApkAdd)
		return { is = "apk add", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfApkAdd))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("apk", { "add" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfApkAdd)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfApkAdd)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfApkAdd)
		return made({ words.checked_text(value) }, {})
	end
	function command.initdb()
		--: returns(OfApkAdd)
		return made({ "--initdb" }, {})
	end
	function command.latest()
		--: returns(OfApkAdd)
		return made({ "--latest" }, {})
	end
	function command.no_chown()
		--: returns(OfApkAdd)
		return made({ "--no-chown" }, {})
	end
	function command.upgrade()
		--: returns(OfApkAdd)
		return made({ "--upgrade" }, {})
	end
	function command.usermode()
		--: returns(OfApkAdd)
		return made({ "--usermode" }, {})
	end
	function command.virtual(value)
		--: is(value, String)
		--: returns(OfApkAdd)
		return made({ "--virtual", words.checked_text(value) }, {  })
	end
	M.add = command
end

--: OfApkAudit = { is = "apk audit", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfApkAudit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfApkAudit)
		return { is = "apk audit", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfApkAudit))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("apk", { "audit" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfApkAudit)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfApkAudit)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfApkAudit)
		return made({ words.checked_text(value) }, {})
	end
	function command.backup()
		--: returns(OfApkAudit)
		return made({ "--backup" }, {})
	end
	function command.check_permissions()
		--: returns(OfApkAudit)
		return made({ "--check-permissions" }, {})
	end
	function command.details()
		--: returns(OfApkAudit)
		return made({ "--details" }, {})
	end
	function command.full()
		--: returns(OfApkAudit)
		return made({ "--full" }, {})
	end
	function command.ignore_busybox_symlinks()
		--: returns(OfApkAudit)
		return made({ "--ignore-busybox-symlinks" }, {})
	end
	function command.packages()
		--: returns(OfApkAudit)
		return made({ "--packages" }, {})
	end
	function command.protected_paths(value)
		--: is(value, Place)
		--: returns(OfApkAudit)
		return made({ "--protected-paths", value.path }, { value })
	end
	function command.recursive()
		--: returns(OfApkAudit)
		return made({ "--recursive" }, {})
	end
	function command.system()
		--: returns(OfApkAudit)
		return made({ "--system" }, {})
	end
	M.audit = command
end

--: OfApkCache = { is = "apk cache", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfApkCache, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfApkCache)
		return { is = "apk cache", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfApkCache))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("apk", { "cache" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfApkCache)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfApkCache)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfApkCache)
		return made({ words.checked_text(value) }, {})
	end
	function command.add_dependencies()
		--: returns(OfApkCache)
		return made({ "--add-dependencies" }, {})
	end
	function command.available()
		--: returns(OfApkCache)
		return made({ "--available" }, {})
	end
	function command.ignore_conflict()
		--: returns(OfApkCache)
		return made({ "--ignore-conflict" }, {})
	end
	function command.latest()
		--: returns(OfApkCache)
		return made({ "--latest" }, {})
	end
	function command.upgrade()
		--: returns(OfApkCache)
		return made({ "--upgrade" }, {})
	end
	function command.simulate(value)
		--: is(value, Optional(String))
		--: returns(OfApkCache)
		if value then return made({ "--simulate=" .. words.checked_text(value) }, {  }) end return made({ "--simulate" }, {})
	end
	M.cache = command
end

--: OfApkConvdb = { is = "apk convdb", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfApkConvdb, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfApkConvdb)
		return { is = "apk convdb", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfApkConvdb))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("apk", { "convdb" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfApkConvdb)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfApkConvdb)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfApkConvdb)
		return made({ words.checked_text(value) }, {})
	end
	M.convdb = command
end

--: OfApkConvndx = { is = "apk convndx", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfApkConvndx, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfApkConvndx)
		return { is = "apk convndx", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfApkConvndx))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("apk", { "convndx" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfApkConvndx)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfApkConvndx)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfApkConvndx)
		return made({ words.checked_text(value) }, {})
	end
	M.convndx = command
end

--: OfApkDel = { is = "apk del", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfApkDel, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfApkDel)
		return { is = "apk del", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfApkDel))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("apk", { "del" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfApkDel)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfApkDel)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfApkDel)
		return made({ words.checked_text(value) }, {})
	end
	function command.rdepends()
		--: returns(OfApkDel)
		return made({ "--rdepends" }, {})
	end
	M.del = command
end

--: OfApkDot = { is = "apk dot", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfApkDot, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfApkDot)
		return { is = "apk dot", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfApkDot))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("apk", { "dot" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfApkDot)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfApkDot)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfApkDot)
		return made({ words.checked_text(value) }, {})
	end
	function command.errors()
		--: returns(OfApkDot)
		return made({ "--errors" }, {})
	end
	M.dot = command
end

--: OfApkExtract = { is = "apk extract", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfApkExtract, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfApkExtract)
		return { is = "apk extract", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfApkExtract))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("apk", { "extract" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfApkExtract)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfApkExtract)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfApkExtract)
		return made({ words.checked_text(value) }, {})
	end
	function command.destination(value)
		--: is(value, Place)
		--: returns(OfApkExtract)
		return made({ "--destination", value.path }, { value })
	end
	function command.no_chown()
		--: returns(OfApkExtract)
		return made({ "--no-chown" }, {})
	end
	M.extract = command
end

--: OfApkFetch = { is = "apk fetch", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfApkFetch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfApkFetch)
		return { is = "apk fetch", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfApkFetch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("apk", { "fetch" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfApkFetch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfApkFetch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfApkFetch)
		return made({ words.checked_text(value) }, {})
	end
	function command.built_after(value)
		--: is(value, String)
		--: returns(OfApkFetch)
		return made({ "--built-after", words.checked_text(value) }, {  })
	end
	function command.link()
		--: returns(OfApkFetch)
		return made({ "--link" }, {})
	end
	function command.pkgname_spec(value)
		--: is(value, String)
		--: returns(OfApkFetch)
		return made({ "--pkgname-spec", words.checked_text(value) }, {  })
	end
	function command.output(value)
		--: is(value, Place)
		--: returns(OfApkFetch)
		return made({ "--output", value.path }, { value })
	end
	function command.simulate(value)
		--: is(value, Optional(String))
		--: returns(OfApkFetch)
		if value then return made({ "--simulate=" .. words.checked_text(value) }, {  }) end return made({ "--simulate" }, {})
	end
	function command.stdout()
		--: returns(OfApkFetch)
		return made({ "--stdout" }, {})
	end
	function command.url()
		--: returns(OfApkFetch)
		return made({ "--url" }, {})
	end
	M.fetch = command
end

--: OfApkFix = { is = "apk fix", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfApkFix, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfApkFix)
		return { is = "apk fix", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfApkFix))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("apk", { "fix" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfApkFix)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfApkFix)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfApkFix)
		return made({ words.checked_text(value) }, {})
	end
	function command.depends()
		--: returns(OfApkFix)
		return made({ "--depends" }, {})
	end
	function command.directory_permissions()
		--: returns(OfApkFix)
		return made({ "--directory-permissions" }, {})
	end
	function command.reinstall()
		--: returns(OfApkFix)
		return made({ "--reinstall" }, {})
	end
	function command.upgrade()
		--: returns(OfApkFix)
		return made({ "--upgrade" }, {})
	end
	function command.xattr()
		--: returns(OfApkFix)
		return made({ "--xattr" }, {})
	end
	M.fix = command
end

--: OfApkIndex = { is = "apk index", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfApkIndex, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfApkIndex)
		return { is = "apk index", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfApkIndex))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("apk", { "index" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfApkIndex)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfApkIndex)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfApkIndex)
		return made({ words.checked_text(value) }, {})
	end
	function command.description(value)
		--: is(value, String)
		--: returns(OfApkIndex)
		return made({ "--description", words.checked_text(value) }, {  })
	end
	function command.index(value)
		--: is(value, String)
		--: returns(OfApkIndex)
		return made({ "--index", words.checked_text(value) }, {  })
	end
	function command.merge()
		--: returns(OfApkIndex)
		return made({ "--merge" }, {})
	end
	function command.no_warnings()
		--: returns(OfApkIndex)
		return made({ "--no-warnings" }, {})
	end
	function command.output(value)
		--: is(value, Place)
		--: returns(OfApkIndex)
		return made({ "--output", value.path }, { value })
	end
	function command.prune_origin()
		--: returns(OfApkIndex)
		return made({ "--prune-origin" }, {})
	end
	function command.rewrite_arch(value)
		--: is(value, String)
		--: returns(OfApkIndex)
		return made({ "--rewrite-arch", words.checked_text(value) }, {  })
	end
	M.index = command
end

--: OfApkInfo = { is = "apk info", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfApkInfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfApkInfo)
		return { is = "apk info", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfApkInfo))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("apk", { "info" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfApkInfo)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfApkInfo)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfApkInfo)
		return made({ words.checked_text(value) }, {})
	end
	function command.W(value)
		--: is(value, Place)
		--: returns(OfApkInfo)
		return made({ "-W", value.path }, { value })
	end
	function command.all()
		--: returns(OfApkInfo)
		return made({ "--all" }, {})
	end
	function command.contents()
		--: returns(OfApkInfo)
		return made({ "--contents" }, {})
	end
	function command.depends()
		--: returns(OfApkInfo)
		return made({ "--depends" }, {})
	end
	function command.description()
		--: returns(OfApkInfo)
		return made({ "--description" }, {})
	end
	function command.exists()
		--: returns(OfApkInfo)
		return made({ "--exists" }, {})
	end
	function command.installed()
		--: returns(OfApkInfo)
		return made({ "--installed" }, {})
	end
	function command.install_if()
		--: returns(OfApkInfo)
		return made({ "--install-if" }, {})
	end
	function command.license()
		--: returns(OfApkInfo)
		return made({ "--license" }, {})
	end
	function command.provides()
		--: returns(OfApkInfo)
		return made({ "--provides" }, {})
	end
	function command.rdepends()
		--: returns(OfApkInfo)
		return made({ "--rdepends" }, {})
	end
	function command.replaces()
		--: returns(OfApkInfo)
		return made({ "--replaces" }, {})
	end
	function command.rinstall_if()
		--: returns(OfApkInfo)
		return made({ "--rinstall-if" }, {})
	end
	function command.size()
		--: returns(OfApkInfo)
		return made({ "--size" }, {})
	end
	function command.triggers()
		--: returns(OfApkInfo)
		return made({ "--triggers" }, {})
	end
	function command.webpage()
		--: returns(OfApkInfo)
		return made({ "--webpage" }, {})
	end
	function command.who_owns()
		--: returns(OfApkInfo)
		return made({ "--who-owns" }, {})
	end
	M.info = command
end

--: OfApkList = { is = "apk list", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfApkList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfApkList)
		return { is = "apk list", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfApkList))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("apk", { "list" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfApkList)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfApkList)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfApkList)
		return made({ words.checked_text(value) }, {})
	end
	function command.available()
		--: returns(OfApkList)
		return made({ "--available" }, {})
	end
	function command.depends()
		--: returns(OfApkList)
		return made({ "--depends" }, {})
	end
	function command.installed()
		--: returns(OfApkList)
		return made({ "--installed" }, {})
	end
	function command.manifest()
		--: returns(OfApkList)
		return made({ "--manifest" }, {})
	end
	function command.origin()
		--: returns(OfApkList)
		return made({ "--origin" }, {})
	end
	function command.orphaned()
		--: returns(OfApkList)
		return made({ "--orphaned" }, {})
	end
	function command.providers()
		--: returns(OfApkList)
		return made({ "--providers" }, {})
	end
	function command.upgradable()
		--: returns(OfApkList)
		return made({ "--upgradable" }, {})
	end
	function command.upgradeable()
		--: returns(OfApkList)
		return made({ "--upgradeable" }, {})
	end
	M.list = command
end

--: OfApkManifest = { is = "apk manifest", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfApkManifest, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfApkManifest)
		return { is = "apk manifest", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfApkManifest))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("apk", { "manifest" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfApkManifest)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfApkManifest)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfApkManifest)
		return made({ words.checked_text(value) }, {})
	end
	M.manifest = command
end

--: OfApkMiscellaneous = { is = "apk miscellaneous", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfApkMiscellaneous, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfApkMiscellaneous)
		return { is = "apk miscellaneous", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfApkMiscellaneous))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("apk", { "miscellaneous" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfApkMiscellaneous)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfApkMiscellaneous)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfApkMiscellaneous)
		return made({ words.checked_text(value) }, {})
	end
	M.miscellaneous = command
end

--: OfApkMkndx = { is = "apk mkndx", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfApkMkndx, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfApkMkndx)
		return { is = "apk mkndx", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfApkMkndx))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("apk", { "mkndx" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfApkMkndx)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfApkMkndx)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfApkMkndx)
		return made({ words.checked_text(value) }, {})
	end
	function command.description(value)
		--: is(value, String)
		--: returns(OfApkMkndx)
		return made({ "--description", words.checked_text(value) }, {  })
	end
	function command.filter_spec(value)
		--: is(value, String)
		--: returns(OfApkMkndx)
		return made({ "--filter-spec", words.checked_text(value) }, {  })
	end
	function command.hash(value)
		--: is(value, String)
		--: returns(OfApkMkndx)
		return made({ "--hash", words.checked_text(value) }, {  })
	end
	function command.index(value)
		--: is(value, String)
		--: returns(OfApkMkndx)
		return made({ "--index", words.checked_text(value) }, {  })
	end
	function command.output(value)
		--: is(value, Place)
		--: returns(OfApkMkndx)
		return made({ "--output", value.path }, { value })
	end
	function command.pkgname_spec(value)
		--: is(value, String)
		--: returns(OfApkMkndx)
		return made({ "--pkgname-spec", words.checked_text(value) }, {  })
	end
	M.mkndx = command
end

--: OfApkMkpkg = { is = "apk mkpkg", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfApkMkpkg, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfApkMkpkg)
		return { is = "apk mkpkg", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfApkMkpkg))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("apk", { "mkpkg" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfApkMkpkg)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfApkMkpkg)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfApkMkpkg)
		return made({ words.checked_text(value) }, {})
	end
	function command.compat(value)
		--: is(value, String)
		--: returns(OfApkMkpkg)
		return made({ "--compat", words.checked_text(value) }, {  })
	end
	function command.files(value)
		--: is(value, Place)
		--: returns(OfApkMkpkg)
		return made({ "--files", value.path }, { value })
	end
	function command.info(value)
		--: is(value, String)
		--: returns(OfApkMkpkg)
		return made({ "--info", words.checked_text(value) }, {  })
	end
	function command.output(value)
		--: is(value, Place)
		--: returns(OfApkMkpkg)
		return made({ "--output", value.path }, { value })
	end
	function command.rootnode(value)
		--: is(value, Optional(String))
		--: returns(OfApkMkpkg)
		if value then return made({ "--rootnode=" .. words.checked_text(value) }, {  }) end return made({ "--rootnode" }, {})
	end
	function command.script(value)
		--: is(value, String)
		--: returns(OfApkMkpkg)
		return made({ "--script", words.checked_text(value) }, {  })
	end
	function command.stdout()
		--: returns(OfApkMkpkg)
		return made({ "--stdout" }, {})
	end
	function command.trigger(value)
		--: is(value, String)
		--: returns(OfApkMkpkg)
		return made({ "--trigger", words.checked_text(value) }, {  })
	end
	function command.xattrs(value)
		--: is(value, Optional(String))
		--: returns(OfApkMkpkg)
		if value then return made({ "--xattrs=" .. words.checked_text(value) }, {  }) end return made({ "--xattrs" }, {})
	end
	M.mkpkg = command
end

--: OfApkPolicy = { is = "apk policy", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfApkPolicy, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfApkPolicy)
		return { is = "apk policy", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfApkPolicy))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("apk", { "policy" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfApkPolicy)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfApkPolicy)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfApkPolicy)
		return made({ words.checked_text(value) }, {})
	end
	M.policy = command
end

--: OfApkQuery = { is = "apk query", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfApkQuery, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfApkQuery)
		return { is = "apk query", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfApkQuery))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("apk", { "query" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfApkQuery)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfApkQuery)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfApkQuery)
		return made({ words.checked_text(value) }, {})
	end
	function command.all_matches()
		--: returns(OfApkQuery)
		return made({ "--all-matches" }, {})
	end
	function command.available()
		--: returns(OfApkQuery)
		return made({ "--available" }, {})
	end
	function command.fields(value)
		--: is(value, String)
		--: returns(OfApkQuery)
		return made({ "--fields", words.checked_text(value) }, {  })
	end
	function command.format(value)
		--: is(value, String)
		--: returns(OfApkQuery)
		return made({ "--format", words.checked_text(value) }, {  })
	end
	function command.from(value)
		--: is(value, String)
		--: returns(OfApkQuery)
		return made({ "--from", words.checked_text(value) }, {  })
	end
	function command.installed()
		--: returns(OfApkQuery)
		return made({ "--installed" }, {})
	end
	function command.match(value)
		--: is(value, String)
		--: returns(OfApkQuery)
		return made({ "--match", words.checked_text(value) }, {  })
	end
	function command.recursive(value)
		--: is(value, String)
		--: returns(OfApkQuery)
		return made({ "--recursive", words.checked_text(value) }, {  })
	end
	function command.summarize(value)
		--: is(value, String)
		--: returns(OfApkQuery)
		return made({ "--summarize", words.checked_text(value) }, {  })
	end
	function command.upgradable()
		--: returns(OfApkQuery)
		return made({ "--upgradable" }, {})
	end
	function command.world()
		--: returns(OfApkQuery)
		return made({ "--world" }, {})
	end
	function command.orphaned()
		--: returns(OfApkQuery)
		return made({ "--orphaned" }, {})
	end
	M.query = command
end

--: OfApkSearch = { is = "apk search", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfApkSearch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfApkSearch)
		return { is = "apk search", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfApkSearch))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("apk", { "search" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfApkSearch)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfApkSearch)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfApkSearch)
		return made({ words.checked_text(value) }, {})
	end
	function command.all()
		--: returns(OfApkSearch)
		return made({ "--all" }, {})
	end
	function command.description()
		--: returns(OfApkSearch)
		return made({ "--description" }, {})
	end
	function command.exact()
		--: returns(OfApkSearch)
		return made({ "--exact" }, {})
	end
	function command.has_origin()
		--: returns(OfApkSearch)
		return made({ "--has-origin" }, {})
	end
	function command.origin()
		--: returns(OfApkSearch)
		return made({ "--origin" }, {})
	end
	function command.rdepends()
		--: returns(OfApkSearch)
		return made({ "--rdepends" }, {})
	end
	M.search = command
end

--: OfApkStats = { is = "apk stats", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfApkStats, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfApkStats)
		return { is = "apk stats", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfApkStats))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("apk", { "stats" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfApkStats)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfApkStats)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfApkStats)
		return made({ words.checked_text(value) }, {})
	end
	M.stats = command
end

--: OfApkUpdate = { is = "apk update", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfApkUpdate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfApkUpdate)
		return { is = "apk update", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfApkUpdate))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("apk", { "update" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfApkUpdate)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfApkUpdate)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfApkUpdate)
		return made({ words.checked_text(value) }, {})
	end
	M.update = command
end

--: OfApkUpgrade = { is = "apk upgrade", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfApkUpgrade, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfApkUpgrade)
		return { is = "apk upgrade", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfApkUpgrade))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("apk", { "upgrade" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfApkUpgrade)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfApkUpgrade)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfApkUpgrade)
		return made({ words.checked_text(value) }, {})
	end
	function command.available()
		--: returns(OfApkUpgrade)
		return made({ "--available" }, {})
	end
	function command.ignore()
		--: returns(OfApkUpgrade)
		return made({ "--ignore" }, {})
	end
	function command.latest()
		--: returns(OfApkUpgrade)
		return made({ "--latest" }, {})
	end
	function command.preupgrade(value)
		--: is(value, Optional(String))
		--: returns(OfApkUpgrade)
		if value then return made({ "--preupgrade=" .. words.checked_text(value) }, {  }) end return made({ "--preupgrade" }, {})
	end
	function command.preupgrade_only()
		--: returns(OfApkUpgrade)
		return made({ "--preupgrade-only" }, {})
	end
	function command.prune()
		--: returns(OfApkUpgrade)
		return made({ "--prune" }, {})
	end
	M.upgrade = command
end

--: OfApkVerify = { is = "apk verify", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfApkVerify, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfApkVerify)
		return { is = "apk verify", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfApkVerify))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("apk", { "verify" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfApkVerify)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfApkVerify)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfApkVerify)
		return made({ words.checked_text(value) }, {})
	end
	M.verify = command
end

--: OfApkVersion = { is = "apk version", words = List(String), required_path_capabilities = List(Place) }
--: extends(OfApkVersion, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		--: returns(OfApkVersion)
		return { is = "apk version", words = list, required_path_capabilities = places }
	end
	function command.call(arguments)
		--: is(arguments, List(OfApkVersion))
		--: returns(Call)
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.create_call("apk", { "version" }, list)
	end
	function command.text(value)
		--: is(value, String)
		--: returns(OfApkVersion)
		return made({ words.checked_operand_text(value) }, {})
	end
	function command.path(place)
		--: is(place, Place)
		--: returns(OfApkVersion)
		return made({ place.path }, { place })
	end
	function command.raw(value)
		--: is(value, String)
		--: returns(OfApkVersion)
		return made({ words.checked_text(value) }, {})
	end
	function command.c(value)
		--: is(value, String)
		--: returns(OfApkVersion)
		return made({ "-c", words.checked_text(value) }, {  })
	end
	function command.t(value)
		--: is(value, String)
		--: returns(OfApkVersion)
		return made({ "-t", words.checked_text(value) }, {  })
	end
	function command.I()
		--: returns(OfApkVersion)
		return made({ "-I" }, {})
	end
	function command.all()
		--: returns(OfApkVersion)
		return made({ "--all" }, {})
	end
	function command.check()
		--: returns(OfApkVersion)
		return made({ "--check" }, {})
	end
	function command.indexes()
		--: returns(OfApkVersion)
		return made({ "--indexes" }, {})
	end
	function command.limit(value)
		--: is(value, String)
		--: returns(OfApkVersion)
		return made({ "--limit", words.checked_text(value) }, {  })
	end
	function command.test()
		--: returns(OfApkVersion)
		return made({ "--test" }, {})
	end
	M.version = command
end

return M
