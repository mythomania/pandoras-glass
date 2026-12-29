-- Made by lua/commands/from_manuals/typed.lua from 28 sources, apk.8 to apk-version.8. Change that or its sources, not this.
local words = require("commands.words")
local places = require("commands.places")

--: local Place = places.Place
--: local Call = words.Call
local M = {}

--: OfApk = { is = "apk", words = List(String), places = List(Place) }
--: extends(OfApk, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "apk", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfApk })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("apk", {  }, list)
	 end
	--: is_function(command.call, { List(OfApk) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfApk })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfApk })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfApk })
	function command.allow_untrusted() return made({ "--allow-untrusted" }, {}) end
	--: is_function(command.allow_untrusted, {  }, { OfApk })
	function command.arch(value) return made({ "--arch", words.text(value) }, {  }) end
	--: is_function(command.arch, { String }, { OfApk })
	function command.cache(value) if value then return made({ "--cache=" .. words.text(value) }, {  }) end return made({ "--cache" }, {}) end
	--: is_function(command.cache, { Optional(String) }, { OfApk })
	function command.cache_dir(value) return made({ "--cache-dir", words.text(value) }, {  }) end
	--: is_function(command.cache_dir, { String }, { OfApk })
	function command.cache_max_age(value) return made({ "--cache-max-age", words.text(value) }, {  }) end
	--: is_function(command.cache_max_age, { String }, { OfApk })
	function command.cache_packages(value) if value then return made({ "--cache-packages=" .. words.text(value) }, {  }) end return made({ "--cache-packages" }, {}) end
	--: is_function(command.cache_packages, { Optional(String) }, { OfApk })
	function command.cache_predownload(value) if value then return made({ "--cache-predownload=" .. words.text(value) }, {  }) end return made({ "--cache-predownload" }, {}) end
	--: is_function(command.cache_predownload, { Optional(String) }, { OfApk })
	function command.check_certificate(value) if value then return made({ "--check-certificate=" .. words.text(value) }, {  }) end return made({ "--check-certificate" }, {}) end
	--: is_function(command.check_certificate, { Optional(String) }, { OfApk })
	function command.force() return made({ "--force" }, {}) end
	--: is_function(command.force, {  }, { OfApk })
	function command.force_binary_stdout() return made({ "--force-binary-stdout" }, {}) end
	--: is_function(command.force_binary_stdout, {  }, { OfApk })
	function command.force_broken_world() return made({ "--force-broken-world" }, {}) end
	--: is_function(command.force_broken_world, {  }, { OfApk })
	function command.force_missing_repositories() return made({ "--force-missing-repositories" }, {}) end
	--: is_function(command.force_missing_repositories, {  }, { OfApk })
	function command.force_no_chroot() return made({ "--force-no-chroot" }, {}) end
	--: is_function(command.force_no_chroot, {  }, { OfApk })
	function command.force_non_repository() return made({ "--force-non-repository" }, {}) end
	--: is_function(command.force_non_repository, {  }, { OfApk })
	function command.force_old_apk() return made({ "--force-old-apk" }, {}) end
	--: is_function(command.force_old_apk, {  }, { OfApk })
	function command.force_overwrite() return made({ "--force-overwrite" }, {}) end
	--: is_function(command.force_overwrite, {  }, { OfApk })
	function command.force_refresh() return made({ "--force-refresh" }, {}) end
	--: is_function(command.force_refresh, {  }, { OfApk })
	function command.help() return made({ "--help" }, {}) end
	--: is_function(command.help, {  }, { OfApk })
	function command.interactive(value) if value then return made({ "--interactive=" .. words.text(value) }, {  }) end return made({ "--interactive" }, {}) end
	--: is_function(command.interactive, { Optional(String) }, { OfApk })
	function command.keys_dir(value) return made({ "--keys-dir", words.text(value) }, {  }) end
	--: is_function(command.keys_dir, { String }, { OfApk })
	function command.legacy_info(value) if value then return made({ "--legacy-info=" .. words.text(value) }, {  }) end return made({ "--legacy-info" }, {}) end
	--: is_function(command.legacy_info, { Optional(String) }, { OfApk })
	function command.logfile(value) if value then return made({ "--logfile=" .. words.text(value) }, {  }) end return made({ "--logfile" }, {}) end
	--: is_function(command.logfile, { Optional(String) }, { OfApk })
	function command.network(value) if value then return made({ "--network=" .. words.text(value) }, {  }) end return made({ "--network" }, {}) end
	--: is_function(command.network, { Optional(String) }, { OfApk })
	function command.preserve_env(value) if value then return made({ "--preserve-env=" .. words.text(value) }, {  }) end return made({ "--preserve-env" }, {}) end
	--: is_function(command.preserve_env, { Optional(String) }, { OfApk })
	function command.pretty_print(value) if value then return made({ "--pretty-print=" .. words.text(value) }, {  }) end return made({ "--pretty-print" }, {}) end
	--: is_function(command.pretty_print, { Optional(String) }, { OfApk })
	function command.preupgrade_depends(value) return made({ "--preupgrade-depends", words.text(value) }, {  }) end
	--: is_function(command.preupgrade_depends, { String }, { OfApk })
	function command.print_arch() return made({ "--print-arch" }, {}) end
	--: is_function(command.print_arch, {  }, { OfApk })
	function command.progress(value) if value then return made({ "--progress=" .. words.text(value) }, {  }) end return made({ "--progress" }, {}) end
	--: is_function(command.progress, { Optional(String) }, { OfApk })
	function command.progress_fd(value) return made({ "--progress-fd", words.text(value) }, {  }) end
	--: is_function(command.progress_fd, { String }, { OfApk })
	function command.purge(value) if value then return made({ "--purge=" .. words.text(value) }, {  }) end return made({ "--purge" }, {}) end
	--: is_function(command.purge, { Optional(String) }, { OfApk })
	function command.quiet() return made({ "--quiet" }, {}) end
	--: is_function(command.quiet, {  }, { OfApk })
	function command.repositories_file(value) return made({ "--repositories-file", words.text(value) }, {  }) end
	--: is_function(command.repositories_file, { String }, { OfApk })
	function command.repository(value) return made({ "--repository", words.text(value) }, {  }) end
	--: is_function(command.repository, { String }, { OfApk })
	function command.repository_config(value) return made({ "--repository-config", words.text(value) }, {  }) end
	--: is_function(command.repository_config, { String }, { OfApk })
	function command.root(value) return made({ "--root", words.text(value) }, {  }) end
	--: is_function(command.root, { String }, { OfApk })
	function command.root_tmpfs(value) if value then return made({ "--root-tmpfs=" .. words.text(value) }, {  }) end return made({ "--root-tmpfs" }, {}) end
	--: is_function(command.root_tmpfs, { Optional(String) }, { OfApk })
	function command.sync(value) if value then return made({ "--sync=" .. words.text(value) }, {  }) end return made({ "--sync" }, {}) end
	--: is_function(command.sync, { Optional(String) }, { OfApk })
	function command.timeout(value) return made({ "--timeout", words.text(value) }, {  }) end
	--: is_function(command.timeout, { String }, { OfApk })
	function command.update_cache() return made({ "--update-cache" }, {}) end
	--: is_function(command.update_cache, {  }, { OfApk })
	function command.uvol_manager(value) return made({ "--uvol-manager", words.text(value) }, {  }) end
	--: is_function(command.uvol_manager, { String }, { OfApk })
	function command.verbose() return made({ "--verbose" }, {}) end
	--: is_function(command.verbose, {  }, { OfApk })
	function command.version() return made({ "--version" }, {}) end
	--: is_function(command.version, {  }, { OfApk })
	function command.wait(value) return made({ "--wait", words.text(value) }, {  }) end
	--: is_function(command.wait, { String }, { OfApk })
	function command.clean_protected(value) if value then return made({ "--clean-protected=" .. words.text(value) }, {  }) end return made({ "--clean-protected" }, {}) end
	--: is_function(command.clean_protected, { Optional(String) }, { OfApk })
	function command.commit_hooks(value) if value then return made({ "--commit-hooks=" .. words.text(value) }, {  }) end return made({ "--commit-hooks" }, {}) end
	--: is_function(command.commit_hooks, { Optional(String) }, { OfApk })
	function command.initramfs_diskless_boot() return made({ "--initramfs-diskless-boot" }, {}) end
	--: is_function(command.initramfs_diskless_boot, {  }, { OfApk })
	function command.overlay_from_stdin() return made({ "--overlay-from-stdin" }, {}) end
	--: is_function(command.overlay_from_stdin, {  }, { OfApk })
	function command.scripts(value) if value then return made({ "--scripts=" .. words.text(value) }, {  }) end return made({ "--scripts" }, {}) end
	--: is_function(command.scripts, { Optional(String) }, { OfApk })
	function command.simulate(value) if value then return made({ "--simulate=" .. words.text(value) }, {  }) end return made({ "--simulate" }, {}) end
	--: is_function(command.simulate, { Optional(String) }, { OfApk })
	function command.compression(value) return made({ "--compression", words.text(value) }, {  }) end
	--: is_function(command.compression, { String }, { OfApk })
	function command.sign_key(value) return made({ "--sign-key", words.text(value) }, {  }) end
	--: is_function(command.sign_key, { String }, { OfApk })
	M.itself = command
end

--: OfApkAdbdump = { is = "apk adbdump", words = List(String), places = List(Place) }
--: extends(OfApkAdbdump, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "apk adbdump", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfApkAdbdump })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("apk", { "adbdump" }, list)
	 end
	--: is_function(command.call, { List(OfApkAdbdump) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfApkAdbdump })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfApkAdbdump })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfApkAdbdump })
	function command.format(value) return made({ "--format", words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfApkAdbdump })
	M.adbdump = command
end

--: OfApkAdbgen = { is = "apk adbgen", words = List(String), places = List(Place) }
--: extends(OfApkAdbgen, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "apk adbgen", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfApkAdbgen })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("apk", { "adbgen" }, list)
	 end
	--: is_function(command.call, { List(OfApkAdbgen) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfApkAdbgen })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfApkAdbgen })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfApkAdbgen })
	M.adbgen = command
end

--: OfApkAdbsign = { is = "apk adbsign", words = List(String), places = List(Place) }
--: extends(OfApkAdbsign, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "apk adbsign", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfApkAdbsign })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("apk", { "adbsign" }, list)
	 end
	--: is_function(command.call, { List(OfApkAdbsign) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfApkAdbsign })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfApkAdbsign })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfApkAdbsign })
	function command.reset_signatures() return made({ "--reset-signatures" }, {}) end
	--: is_function(command.reset_signatures, {  }, { OfApkAdbsign })
	M.adbsign = command
end

--: OfApkAdd = { is = "apk add", words = List(String), places = List(Place) }
--: extends(OfApkAdd, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "apk add", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfApkAdd })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("apk", { "add" }, list)
	 end
	--: is_function(command.call, { List(OfApkAdd) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfApkAdd })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfApkAdd })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfApkAdd })
	function command.initdb() return made({ "--initdb" }, {}) end
	--: is_function(command.initdb, {  }, { OfApkAdd })
	function command.latest() return made({ "--latest" }, {}) end
	--: is_function(command.latest, {  }, { OfApkAdd })
	function command.no_chown() return made({ "--no-chown" }, {}) end
	--: is_function(command.no_chown, {  }, { OfApkAdd })
	function command.upgrade() return made({ "--upgrade" }, {}) end
	--: is_function(command.upgrade, {  }, { OfApkAdd })
	function command.usermode() return made({ "--usermode" }, {}) end
	--: is_function(command.usermode, {  }, { OfApkAdd })
	function command.virtual(value) return made({ "--virtual", words.text(value) }, {  }) end
	--: is_function(command.virtual, { String }, { OfApkAdd })
	M.add = command
end

--: OfApkAudit = { is = "apk audit", words = List(String), places = List(Place) }
--: extends(OfApkAudit, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "apk audit", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfApkAudit })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("apk", { "audit" }, list)
	 end
	--: is_function(command.call, { List(OfApkAudit) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfApkAudit })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfApkAudit })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfApkAudit })
	function command.backup() return made({ "--backup" }, {}) end
	--: is_function(command.backup, {  }, { OfApkAudit })
	function command.check_permissions() return made({ "--check-permissions" }, {}) end
	--: is_function(command.check_permissions, {  }, { OfApkAudit })
	function command.details() return made({ "--details" }, {}) end
	--: is_function(command.details, {  }, { OfApkAudit })
	function command.full() return made({ "--full" }, {}) end
	--: is_function(command.full, {  }, { OfApkAudit })
	function command.ignore_busybox_symlinks() return made({ "--ignore-busybox-symlinks" }, {}) end
	--: is_function(command.ignore_busybox_symlinks, {  }, { OfApkAudit })
	function command.packages() return made({ "--packages" }, {}) end
	--: is_function(command.packages, {  }, { OfApkAudit })
	function command.protected_paths(value) return made({ "--protected-paths", value.path }, { value }) end
	--: is_function(command.protected_paths, { Place }, { OfApkAudit })
	function command.recursive() return made({ "--recursive" }, {}) end
	--: is_function(command.recursive, {  }, { OfApkAudit })
	function command.system() return made({ "--system" }, {}) end
	--: is_function(command.system, {  }, { OfApkAudit })
	M.audit = command
end

--: OfApkCache = { is = "apk cache", words = List(String), places = List(Place) }
--: extends(OfApkCache, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "apk cache", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfApkCache })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("apk", { "cache" }, list)
	 end
	--: is_function(command.call, { List(OfApkCache) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfApkCache })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfApkCache })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfApkCache })
	function command.add_dependencies() return made({ "--add-dependencies" }, {}) end
	--: is_function(command.add_dependencies, {  }, { OfApkCache })
	function command.available() return made({ "--available" }, {}) end
	--: is_function(command.available, {  }, { OfApkCache })
	function command.ignore_conflict() return made({ "--ignore-conflict" }, {}) end
	--: is_function(command.ignore_conflict, {  }, { OfApkCache })
	function command.latest() return made({ "--latest" }, {}) end
	--: is_function(command.latest, {  }, { OfApkCache })
	function command.upgrade() return made({ "--upgrade" }, {}) end
	--: is_function(command.upgrade, {  }, { OfApkCache })
	function command.simulate(value) if value then return made({ "--simulate=" .. words.text(value) }, {  }) end return made({ "--simulate" }, {}) end
	--: is_function(command.simulate, { Optional(String) }, { OfApkCache })
	M.cache = command
end

--: OfApkConvdb = { is = "apk convdb", words = List(String), places = List(Place) }
--: extends(OfApkConvdb, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "apk convdb", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfApkConvdb })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("apk", { "convdb" }, list)
	 end
	--: is_function(command.call, { List(OfApkConvdb) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfApkConvdb })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfApkConvdb })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfApkConvdb })
	M.convdb = command
end

--: OfApkConvndx = { is = "apk convndx", words = List(String), places = List(Place) }
--: extends(OfApkConvndx, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "apk convndx", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfApkConvndx })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("apk", { "convndx" }, list)
	 end
	--: is_function(command.call, { List(OfApkConvndx) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfApkConvndx })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfApkConvndx })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfApkConvndx })
	M.convndx = command
end

--: OfApkDel = { is = "apk del", words = List(String), places = List(Place) }
--: extends(OfApkDel, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "apk del", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfApkDel })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("apk", { "del" }, list)
	 end
	--: is_function(command.call, { List(OfApkDel) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfApkDel })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfApkDel })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfApkDel })
	function command.rdepends() return made({ "--rdepends" }, {}) end
	--: is_function(command.rdepends, {  }, { OfApkDel })
	M.del = command
end

--: OfApkDot = { is = "apk dot", words = List(String), places = List(Place) }
--: extends(OfApkDot, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "apk dot", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfApkDot })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("apk", { "dot" }, list)
	 end
	--: is_function(command.call, { List(OfApkDot) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfApkDot })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfApkDot })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfApkDot })
	function command.errors() return made({ "--errors" }, {}) end
	--: is_function(command.errors, {  }, { OfApkDot })
	M.dot = command
end

--: OfApkExtract = { is = "apk extract", words = List(String), places = List(Place) }
--: extends(OfApkExtract, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "apk extract", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfApkExtract })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("apk", { "extract" }, list)
	 end
	--: is_function(command.call, { List(OfApkExtract) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfApkExtract })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfApkExtract })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfApkExtract })
	function command.destination(value) return made({ "--destination", value.path }, { value }) end
	--: is_function(command.destination, { Place }, { OfApkExtract })
	function command.no_chown() return made({ "--no-chown" }, {}) end
	--: is_function(command.no_chown, {  }, { OfApkExtract })
	M.extract = command
end

--: OfApkFetch = { is = "apk fetch", words = List(String), places = List(Place) }
--: extends(OfApkFetch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "apk fetch", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfApkFetch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("apk", { "fetch" }, list)
	 end
	--: is_function(command.call, { List(OfApkFetch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfApkFetch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfApkFetch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfApkFetch })
	function command.built_after(value) return made({ "--built-after", words.text(value) }, {  }) end
	--: is_function(command.built_after, { String }, { OfApkFetch })
	function command.link() return made({ "--link" }, {}) end
	--: is_function(command.link, {  }, { OfApkFetch })
	function command.pkgname_spec(value) return made({ "--pkgname-spec", words.text(value) }, {  }) end
	--: is_function(command.pkgname_spec, { String }, { OfApkFetch })
	function command.output(value) return made({ "--output", value.path }, { value }) end
	--: is_function(command.output, { Place }, { OfApkFetch })
	function command.simulate(value) if value then return made({ "--simulate=" .. words.text(value) }, {  }) end return made({ "--simulate" }, {}) end
	--: is_function(command.simulate, { Optional(String) }, { OfApkFetch })
	function command.stdout() return made({ "--stdout" }, {}) end
	--: is_function(command.stdout, {  }, { OfApkFetch })
	function command.url() return made({ "--url" }, {}) end
	--: is_function(command.url, {  }, { OfApkFetch })
	M.fetch = command
end

--: OfApkFix = { is = "apk fix", words = List(String), places = List(Place) }
--: extends(OfApkFix, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "apk fix", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfApkFix })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("apk", { "fix" }, list)
	 end
	--: is_function(command.call, { List(OfApkFix) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfApkFix })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfApkFix })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfApkFix })
	function command.depends() return made({ "--depends" }, {}) end
	--: is_function(command.depends, {  }, { OfApkFix })
	function command.directory_permissions() return made({ "--directory-permissions" }, {}) end
	--: is_function(command.directory_permissions, {  }, { OfApkFix })
	function command.reinstall() return made({ "--reinstall" }, {}) end
	--: is_function(command.reinstall, {  }, { OfApkFix })
	function command.upgrade() return made({ "--upgrade" }, {}) end
	--: is_function(command.upgrade, {  }, { OfApkFix })
	function command.xattr() return made({ "--xattr" }, {}) end
	--: is_function(command.xattr, {  }, { OfApkFix })
	M.fix = command
end

--: OfApkIndex = { is = "apk index", words = List(String), places = List(Place) }
--: extends(OfApkIndex, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "apk index", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfApkIndex })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("apk", { "index" }, list)
	 end
	--: is_function(command.call, { List(OfApkIndex) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfApkIndex })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfApkIndex })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfApkIndex })
	function command.description(value) return made({ "--description", words.text(value) }, {  }) end
	--: is_function(command.description, { String }, { OfApkIndex })
	function command.index(value) return made({ "--index", words.text(value) }, {  }) end
	--: is_function(command.index, { String }, { OfApkIndex })
	function command.merge() return made({ "--merge" }, {}) end
	--: is_function(command.merge, {  }, { OfApkIndex })
	function command.no_warnings() return made({ "--no-warnings" }, {}) end
	--: is_function(command.no_warnings, {  }, { OfApkIndex })
	function command.output(value) return made({ "--output", value.path }, { value }) end
	--: is_function(command.output, { Place }, { OfApkIndex })
	function command.prune_origin() return made({ "--prune-origin" }, {}) end
	--: is_function(command.prune_origin, {  }, { OfApkIndex })
	function command.rewrite_arch(value) return made({ "--rewrite-arch", words.text(value) }, {  }) end
	--: is_function(command.rewrite_arch, { String }, { OfApkIndex })
	M.index = command
end

--: OfApkInfo = { is = "apk info", words = List(String), places = List(Place) }
--: extends(OfApkInfo, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "apk info", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfApkInfo })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("apk", { "info" }, list)
	 end
	--: is_function(command.call, { List(OfApkInfo) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfApkInfo })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfApkInfo })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfApkInfo })
	function command.W(value) return made({ "-W", value.path }, { value }) end
	--: is_function(command.W, { Place }, { OfApkInfo })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfApkInfo })
	function command.contents() return made({ "--contents" }, {}) end
	--: is_function(command.contents, {  }, { OfApkInfo })
	function command.depends() return made({ "--depends" }, {}) end
	--: is_function(command.depends, {  }, { OfApkInfo })
	function command.description() return made({ "--description" }, {}) end
	--: is_function(command.description, {  }, { OfApkInfo })
	function command.exists() return made({ "--exists" }, {}) end
	--: is_function(command.exists, {  }, { OfApkInfo })
	function command.installed() return made({ "--installed" }, {}) end
	--: is_function(command.installed, {  }, { OfApkInfo })
	function command.install_if() return made({ "--install-if" }, {}) end
	--: is_function(command.install_if, {  }, { OfApkInfo })
	function command.license() return made({ "--license" }, {}) end
	--: is_function(command.license, {  }, { OfApkInfo })
	function command.provides() return made({ "--provides" }, {}) end
	--: is_function(command.provides, {  }, { OfApkInfo })
	function command.rdepends() return made({ "--rdepends" }, {}) end
	--: is_function(command.rdepends, {  }, { OfApkInfo })
	function command.replaces() return made({ "--replaces" }, {}) end
	--: is_function(command.replaces, {  }, { OfApkInfo })
	function command.rinstall_if() return made({ "--rinstall-if" }, {}) end
	--: is_function(command.rinstall_if, {  }, { OfApkInfo })
	function command.size() return made({ "--size" }, {}) end
	--: is_function(command.size, {  }, { OfApkInfo })
	function command.triggers() return made({ "--triggers" }, {}) end
	--: is_function(command.triggers, {  }, { OfApkInfo })
	function command.webpage() return made({ "--webpage" }, {}) end
	--: is_function(command.webpage, {  }, { OfApkInfo })
	function command.who_owns() return made({ "--who-owns" }, {}) end
	--: is_function(command.who_owns, {  }, { OfApkInfo })
	M.info = command
end

--: OfApkList = { is = "apk list", words = List(String), places = List(Place) }
--: extends(OfApkList, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "apk list", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfApkList })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("apk", { "list" }, list)
	 end
	--: is_function(command.call, { List(OfApkList) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfApkList })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfApkList })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfApkList })
	function command.available() return made({ "--available" }, {}) end
	--: is_function(command.available, {  }, { OfApkList })
	function command.depends() return made({ "--depends" }, {}) end
	--: is_function(command.depends, {  }, { OfApkList })
	function command.installed() return made({ "--installed" }, {}) end
	--: is_function(command.installed, {  }, { OfApkList })
	function command.manifest() return made({ "--manifest" }, {}) end
	--: is_function(command.manifest, {  }, { OfApkList })
	function command.origin() return made({ "--origin" }, {}) end
	--: is_function(command.origin, {  }, { OfApkList })
	function command.orphaned() return made({ "--orphaned" }, {}) end
	--: is_function(command.orphaned, {  }, { OfApkList })
	function command.providers() return made({ "--providers" }, {}) end
	--: is_function(command.providers, {  }, { OfApkList })
	function command.upgradable() return made({ "--upgradable" }, {}) end
	--: is_function(command.upgradable, {  }, { OfApkList })
	function command.upgradeable() return made({ "--upgradeable" }, {}) end
	--: is_function(command.upgradeable, {  }, { OfApkList })
	M.list = command
end

--: OfApkManifest = { is = "apk manifest", words = List(String), places = List(Place) }
--: extends(OfApkManifest, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "apk manifest", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfApkManifest })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("apk", { "manifest" }, list)
	 end
	--: is_function(command.call, { List(OfApkManifest) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfApkManifest })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfApkManifest })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfApkManifest })
	M.manifest = command
end

--: OfApkMiscellaneous = { is = "apk miscellaneous", words = List(String), places = List(Place) }
--: extends(OfApkMiscellaneous, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "apk miscellaneous", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfApkMiscellaneous })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("apk", { "miscellaneous" }, list)
	 end
	--: is_function(command.call, { List(OfApkMiscellaneous) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfApkMiscellaneous })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfApkMiscellaneous })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfApkMiscellaneous })
	M.miscellaneous = command
end

--: OfApkMkndx = { is = "apk mkndx", words = List(String), places = List(Place) }
--: extends(OfApkMkndx, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "apk mkndx", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfApkMkndx })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("apk", { "mkndx" }, list)
	 end
	--: is_function(command.call, { List(OfApkMkndx) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfApkMkndx })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfApkMkndx })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfApkMkndx })
	function command.description(value) return made({ "--description", words.text(value) }, {  }) end
	--: is_function(command.description, { String }, { OfApkMkndx })
	function command.filter_spec(value) return made({ "--filter-spec", words.text(value) }, {  }) end
	--: is_function(command.filter_spec, { String }, { OfApkMkndx })
	function command.hash(value) return made({ "--hash", words.text(value) }, {  }) end
	--: is_function(command.hash, { String }, { OfApkMkndx })
	function command.index(value) return made({ "--index", words.text(value) }, {  }) end
	--: is_function(command.index, { String }, { OfApkMkndx })
	function command.output(value) return made({ "--output", value.path }, { value }) end
	--: is_function(command.output, { Place }, { OfApkMkndx })
	function command.pkgname_spec(value) return made({ "--pkgname-spec", words.text(value) }, {  }) end
	--: is_function(command.pkgname_spec, { String }, { OfApkMkndx })
	M.mkndx = command
end

--: OfApkMkpkg = { is = "apk mkpkg", words = List(String), places = List(Place) }
--: extends(OfApkMkpkg, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "apk mkpkg", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfApkMkpkg })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("apk", { "mkpkg" }, list)
	 end
	--: is_function(command.call, { List(OfApkMkpkg) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfApkMkpkg })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfApkMkpkg })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfApkMkpkg })
	function command.compat(value) return made({ "--compat", words.text(value) }, {  }) end
	--: is_function(command.compat, { String }, { OfApkMkpkg })
	function command.files(value) return made({ "--files", value.path }, { value }) end
	--: is_function(command.files, { Place }, { OfApkMkpkg })
	function command.info(value) return made({ "--info", words.text(value) }, {  }) end
	--: is_function(command.info, { String }, { OfApkMkpkg })
	function command.output(value) return made({ "--output", value.path }, { value }) end
	--: is_function(command.output, { Place }, { OfApkMkpkg })
	function command.rootnode(value) if value then return made({ "--rootnode=" .. words.text(value) }, {  }) end return made({ "--rootnode" }, {}) end
	--: is_function(command.rootnode, { Optional(String) }, { OfApkMkpkg })
	function command.script(value) return made({ "--script", words.text(value) }, {  }) end
	--: is_function(command.script, { String }, { OfApkMkpkg })
	function command.stdout() return made({ "--stdout" }, {}) end
	--: is_function(command.stdout, {  }, { OfApkMkpkg })
	function command.trigger(value) return made({ "--trigger", words.text(value) }, {  }) end
	--: is_function(command.trigger, { String }, { OfApkMkpkg })
	function command.xattrs(value) if value then return made({ "--xattrs=" .. words.text(value) }, {  }) end return made({ "--xattrs" }, {}) end
	--: is_function(command.xattrs, { Optional(String) }, { OfApkMkpkg })
	M.mkpkg = command
end

--: OfApkPolicy = { is = "apk policy", words = List(String), places = List(Place) }
--: extends(OfApkPolicy, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "apk policy", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfApkPolicy })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("apk", { "policy" }, list)
	 end
	--: is_function(command.call, { List(OfApkPolicy) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfApkPolicy })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfApkPolicy })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfApkPolicy })
	M.policy = command
end

--: OfApkQuery = { is = "apk query", words = List(String), places = List(Place) }
--: extends(OfApkQuery, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "apk query", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfApkQuery })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("apk", { "query" }, list)
	 end
	--: is_function(command.call, { List(OfApkQuery) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfApkQuery })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfApkQuery })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfApkQuery })
	function command.all_matches() return made({ "--all-matches" }, {}) end
	--: is_function(command.all_matches, {  }, { OfApkQuery })
	function command.available() return made({ "--available" }, {}) end
	--: is_function(command.available, {  }, { OfApkQuery })
	function command.fields(value) return made({ "--fields", words.text(value) }, {  }) end
	--: is_function(command.fields, { String }, { OfApkQuery })
	function command.format(value) return made({ "--format", words.text(value) }, {  }) end
	--: is_function(command.format, { String }, { OfApkQuery })
	function command.from(value) return made({ "--from", words.text(value) }, {  }) end
	--: is_function(command.from, { String }, { OfApkQuery })
	function command.installed() return made({ "--installed" }, {}) end
	--: is_function(command.installed, {  }, { OfApkQuery })
	function command.match(value) return made({ "--match", words.text(value) }, {  }) end
	--: is_function(command.match, { String }, { OfApkQuery })
	function command.recursive(value) return made({ "--recursive", words.text(value) }, {  }) end
	--: is_function(command.recursive, { String }, { OfApkQuery })
	function command.summarize(value) return made({ "--summarize", words.text(value) }, {  }) end
	--: is_function(command.summarize, { String }, { OfApkQuery })
	function command.upgradable() return made({ "--upgradable" }, {}) end
	--: is_function(command.upgradable, {  }, { OfApkQuery })
	function command.world() return made({ "--world" }, {}) end
	--: is_function(command.world, {  }, { OfApkQuery })
	function command.orphaned() return made({ "--orphaned" }, {}) end
	--: is_function(command.orphaned, {  }, { OfApkQuery })
	M.query = command
end

--: OfApkSearch = { is = "apk search", words = List(String), places = List(Place) }
--: extends(OfApkSearch, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "apk search", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfApkSearch })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("apk", { "search" }, list)
	 end
	--: is_function(command.call, { List(OfApkSearch) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfApkSearch })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfApkSearch })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfApkSearch })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfApkSearch })
	function command.description() return made({ "--description" }, {}) end
	--: is_function(command.description, {  }, { OfApkSearch })
	function command.exact() return made({ "--exact" }, {}) end
	--: is_function(command.exact, {  }, { OfApkSearch })
	function command.has_origin() return made({ "--has-origin" }, {}) end
	--: is_function(command.has_origin, {  }, { OfApkSearch })
	function command.origin() return made({ "--origin" }, {}) end
	--: is_function(command.origin, {  }, { OfApkSearch })
	function command.rdepends() return made({ "--rdepends" }, {}) end
	--: is_function(command.rdepends, {  }, { OfApkSearch })
	M.search = command
end

--: OfApkStats = { is = "apk stats", words = List(String), places = List(Place) }
--: extends(OfApkStats, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "apk stats", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfApkStats })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("apk", { "stats" }, list)
	 end
	--: is_function(command.call, { List(OfApkStats) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfApkStats })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfApkStats })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfApkStats })
	M.stats = command
end

--: OfApkUpdate = { is = "apk update", words = List(String), places = List(Place) }
--: extends(OfApkUpdate, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "apk update", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfApkUpdate })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("apk", { "update" }, list)
	 end
	--: is_function(command.call, { List(OfApkUpdate) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfApkUpdate })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfApkUpdate })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfApkUpdate })
	M.update = command
end

--: OfApkUpgrade = { is = "apk upgrade", words = List(String), places = List(Place) }
--: extends(OfApkUpgrade, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "apk upgrade", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfApkUpgrade })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("apk", { "upgrade" }, list)
	 end
	--: is_function(command.call, { List(OfApkUpgrade) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfApkUpgrade })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfApkUpgrade })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfApkUpgrade })
	function command.available() return made({ "--available" }, {}) end
	--: is_function(command.available, {  }, { OfApkUpgrade })
	function command.ignore() return made({ "--ignore" }, {}) end
	--: is_function(command.ignore, {  }, { OfApkUpgrade })
	function command.latest() return made({ "--latest" }, {}) end
	--: is_function(command.latest, {  }, { OfApkUpgrade })
	function command.preupgrade(value) if value then return made({ "--preupgrade=" .. words.text(value) }, {  }) end return made({ "--preupgrade" }, {}) end
	--: is_function(command.preupgrade, { Optional(String) }, { OfApkUpgrade })
	function command.preupgrade_only() return made({ "--preupgrade-only" }, {}) end
	--: is_function(command.preupgrade_only, {  }, { OfApkUpgrade })
	function command.prune() return made({ "--prune" }, {}) end
	--: is_function(command.prune, {  }, { OfApkUpgrade })
	M.upgrade = command
end

--: OfApkVerify = { is = "apk verify", words = List(String), places = List(Place) }
--: extends(OfApkVerify, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "apk verify", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfApkVerify })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("apk", { "verify" }, list)
	 end
	--: is_function(command.call, { List(OfApkVerify) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfApkVerify })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfApkVerify })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfApkVerify })
	M.verify = command
end

--: OfApkVersion = { is = "apk version", words = List(String), places = List(Place) }
--: extends(OfApkVersion, words.Argument)
do
	local command = {}
	local function made(list, places)
		--: is(list, List(String))
		--: is(places, List(Place))
		return { is = "apk version", words = list, places = places }
	end
	--: is_function(made, { List(String), List(Place) }, { OfApkVersion })
	function command.call(arguments) 
		local list = {} --: is(list, List(words.Argument))
		for index, argument in ipairs(arguments) do list[index] = argument end
		return words.call("apk", { "version" }, list)
	 end
	--: is_function(command.call, { List(OfApkVersion) }, { Call })
	function command.text(value) return made({ words.operand_text(value) }, {}) end
	--: is_function(command.text, { String }, { OfApkVersion })
	function command.path(place) return made({ place.path }, { place }) end
	--: is_function(command.path, { Place }, { OfApkVersion })
	function command.raw(value) return made({ words.text(value) }, {}) end
	--: is_function(command.raw, { String }, { OfApkVersion })
	function command.c(value) return made({ "-c", words.text(value) }, {  }) end
	--: is_function(command.c, { String }, { OfApkVersion })
	function command.t(value) return made({ "-t", words.text(value) }, {  }) end
	--: is_function(command.t, { String }, { OfApkVersion })
	function command.I() return made({ "-I" }, {}) end
	--: is_function(command.I, {  }, { OfApkVersion })
	function command.all() return made({ "--all" }, {}) end
	--: is_function(command.all, {  }, { OfApkVersion })
	function command.check() return made({ "--check" }, {}) end
	--: is_function(command.check, {  }, { OfApkVersion })
	function command.indexes() return made({ "--indexes" }, {}) end
	--: is_function(command.indexes, {  }, { OfApkVersion })
	function command.limit(value) return made({ "--limit", words.text(value) }, {  }) end
	--: is_function(command.limit, { String }, { OfApkVersion })
	function command.test() return made({ "--test" }, {}) end
	--: is_function(command.test, {  }, { OfApkVersion })
	M.version = command
end

return M
