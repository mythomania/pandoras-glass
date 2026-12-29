-- Shows an extension of another program as a page: a .vsix file, or a row of the list of installed extensions (extensions.listed_extensions). The page is made as Markdown, which the Way for
-- documents displays, as for installed software. What is in an extension comes from a stranger: only its readme can have a form of its own, and it comes last, below a heading that says so.
--
--   extension.new(here, document, list_at) -> { of_files, of_rows }: two Ways. document: everything.ways.document's. list_at: the address of the list
--     here: ExtensionsHere:
--       found_programs: the programs on this computer, of extensions.extensible. known_extensions: what is installed in them. changes_extensions: installs and uninstalls
--       open_package(at, told): the file at this address, and what is in it as a folder. open_installed(path) -> the folder of an installed extension
--       show_address(at, name): opens what is there. address_of_path(path)
--     of_files: with "Install…" and "Uninstall…", which name the app and ask first. What each app has is asked when the file is opened, by running its command
--
-- A link of the page is "?files", or "?path=" and a path: neither is a file seen from the page. Other links without a scheme are the readme's, and lead to a file of the extension.
local changing = require("everything.changing_extensions")
local changes = require("things.changes")
local disk = require("everything.disk")
local doing = require("everything.doing")
local extensible = require("extensions.extensible")
local files = require("files.file")
local folders = require("folders.folder")
local invoking = require("actions.invoking")
local kinds = require("files.kinds")
local links = require("everything.links")
local listed = require("extensions.listed_extensions")
local packages = require("extensions.vscode_package")
local percent = require("web.percent")
local results = require("results")
local thing = require("everything.thing")
local things = require("ui.things")
local way = require("everything.way")

--: local Extensible = extensible.ExtensibleProgram
--: OpenedPackage = { package_file = files.File, package_inside = folders.Folder }
--: ExtensionsHere = {
--:   found_programs = List(Extensible),
--:   known_extensions = listed.ExtensionsOfAll,
--:   changes_extensions = changing.ChangingExtensions,
--:   open_package = Function({ String, results.Told(OpenedPackage) }, { results.Running }),
--:   open_installed = Function({ String }, { folders.Folder }),
--:   show_address = Function({ String, String }, {}),
--:   address_of_path = Function({ String }, { String }),
--: }
--: ExtensionWays = { of_files = way.Way, of_rows = way.Way }
-- What a page is about. contents_at: the address of the folder with the extension's files.
--: ShownExtension = { shown_package = packages.ExtensionPackage, contents_at = Optional(String), from_file = Optional(files.File) }

local M = {}

local PATH, FILES = "?path=", "?files"
local ROW = "finding.listing.Row"
local ENDING = "vsix"
local MOST_COMPILED = 20

-- Markdown's own signs in a text that is none, on one line.
local function plain(text)
	--: is(text, String)
	return (text:gsub("[\\`*_{}%[%]<>#|~&!]", "\\%0"):gsub("%s+", " "))
end
--: is_function(plain, { String }, { String })
-- A web address as it is, but only one that a browser opens.
local function linked(address)
	--: is(address, String)
	local short = address:match("^git%+(https://.*)$") or address
	if not short:find("^https?://[^%s<>()\"\\]+$") then return plain(address) end
	return "[" .. plain(short) .. "](" .. short .. ")"
end
--: is_function(linked, { String }, { String })

local function write(own, written, folder)
	--: is(own, packages.ExtensionPackage); is(written, Function({ String, OneOf(String, Number) }, { String })); is(folder, Optional(String))
	local manifest = own.package_manifest
	local out = { "# " .. plain(manifest.claimed_name), "" } --: is(out, List(String))
	local about = manifest.claimed_about
	if about then out[#out + 1], out[#out + 2] = plain(about), "" end
	out[#out + 1], out[#out + 2] = "| | |", "|---|---|"
	local function fact(label, value)
		--: is(label, String); is(value, Optional(String))
		if value then out[#out + 1] = "| " .. label .. " | " .. value .. " |" end
	end
	--: is_function(fact, { String, Optional(String) }, {})
	local engine, license, homepage, repository = manifest.made_for, manifest.claimed_license, manifest.claimed_homepage, manifest.claimed_repository
	fact("Version", plain(manifest.claimed_version))
	fact("Publisher", plain(manifest.claimed_publisher) .. " (as the extension says, not verified)")
	fact("ID", plain(manifest.claimed_id))
	fact("For VS Code", engine and plain(engine))
	fact("License", license and plain(license))
	fact("Website", homepage and linked(homepage))
	fact("Source code", repository and linked(repository))
	fact("Folder", folder and "[" .. plain(folder) .. "](" .. PATH .. folder:gsub("[^%w/._~-]", function(one) return ("%%%02X"):format(one:byte() or 0) end) .. ")")
	local function section(title, lines)
		--: is(title, String); is(lines, List(String))
		if #lines == 0 then return end
		out[#out + 1], out[#out + 2], out[#out + 3] = "", title, ""
		for _, line in ipairs(lines) do out[#out + 1] = "- " .. line end
	end
	--: is_function(section, { String, List(String) }, {})
	local function all_plain(lines)
		--: is(lines, List(String))
		local all = {} --: is(all, List(String))
		for i, line in ipairs(lines) do all[i] = plain(line) end
		return all
	end
	--: is_function(all_plain, { List(String) }, { List(String) })
	section("## What it can do", all_plain(manifest.can_do))
	section("## When its code starts", all_plain(manifest.begins_when))
	if #manifest.contributions > 0 then out[#out + 1], out[#out + 2] = "", "## What it adds" end
	for _, one in ipairs(manifest.contributions) do
		local items = all_plain(one.point_items)
		if one.point_count > #items then items[#items + 1] = written("count", one.point_count - #items) .. " more" end
		section("### " .. plain(one.point_label) .. " (" .. one.point_count .. ")", items)
	end
	local inside = { "[Show files](" .. FILES .. "): " .. (own.is_all_counted and "" or "more than ") .. own.file_count .. (own.file_count == 1 and " file, " or " files, ") .. written("size_bytes", own.content_bytes) } --: is(inside, List(String))
	for i, path in ipairs(own.compiled_files) do
		if i > MOST_COMPILED then
			inside[#inside + 1] = "And " .. #own.compiled_files - MOST_COMPILED .. " more compiled programs or libraries"
			break
		end
		inside[#inside + 1] = "Compiled program or library: " .. plain(path)
	end
	section("## Files", inside)
	local readme = own.readme_text
	if readme then out[#out + 1], out[#out + 2], out[#out + 3], out[#out + 4] = "", "## Readme of the extension", "", readme end
	return table.concat(out, "\n") .. "\n"
end
--: is_function(write, { packages.ExtensionPackage, Function({ String, OneOf(String, Number) }, { String }), Optional(String) }, { String })

function M.new(here, document, list_at)
	--: is(here, ExtensionsHere); is(document, way.Way); is(list_at, String)
	local known, programs = here.known_extensions, here.found_programs

	local function installed_in(program, id)
		--: is(program, Extensible); is(id, String)
		local there = known.known_in(program)
		for _, one in ipairs(there and there.extensions or {}) do if one.extension_id:lower() == id:lower() then return one end end
		return nil
	end
	--: is_function(installed_in, { Extensible, String }, { Optional(extensible.InstalledExtension) })

	-- look(told): reads what is shown, again each time. gone: what is said when it's no longer there.
	local function show(around, look, gone, told)
		--: is(around, way.Around); is(look, Function({ results.Told(ShownExtension) }, {})); is(gone, String); is(told, Function({ Optional(way.View), String }, {}))
		local shown, text, is_gone, is_closed = nil, "", false, false --: is(shown, Optional(ShownExtension)); is(text, String)
		local noted, is_changing = changes.new(), false
		local troubles = {} --: is(troubles, Map(String, String))
		local written = around.written
		local function value_of(name, value) return written and written(name, value) or tostring(value) end
		--: is_function(value_of, { String, OneOf(String, Number) }, { String })
		local function read(done)
			--: is(done, Function({ Optional(String) }, {}))
			look(function(found)
				if is_closed then return end
				if found.is == "done" then
					local own = found.value
					local folder = not own.from_file and own.contents_at and disk.path_of(own.contents_at) or nil
					shown, text, is_gone = own, write(own.shown_package, value_of, folder), false
					noted:wrote("installed")
					return done(nil)
				end
				is_gone = true
				done(results.why(found))
			end)
		end
		--: is_function(read, { Function({ Optional(String) }, {}) }, {})

		local function follow_link(address)
			--: is(address, String)
			local path, inside_at = address:match("^%?path=(.*)$"), shown and shown.contents_at
			if path then
				local decoded = percent.decoded(path)
				return here.show_address(here.address_of_path(decoded), decoded:match("[^/]+$") or decoded)
			end
			if address == FILES then
				if inside_at then here.show_address(inside_at, around.thing.name) end
				return
			end
			if links.is_web(address) then
				local follow = around.follow_link
				if follow then follow(address) end
				return
			end
			local names = links.names(address)
			if not names or not inside_at or #names == 0 then return end
			local at = inside_at
			for _, name in ipairs(names) do
				if name == ".." then return around.say("The link's target isn't in the extension.") end
				at = thing.in_folder(around.reach, at, name)
			end
			around.reach.find(at, function(found)
				if is_closed then return end
				if found.is ~= "done" then return around.say("The link's target isn't in the extension.") end
				here.show_address(at, names[#names] or "")
			end)
		end
		--: is_function(follow_link, { String }, {})

		-- Installing and uninstalling -----------------------------------------------------------------------

		local function done(change, why)
			is_changing = false
			noted:wrote("installed")
			if change then around.did(change) end
			around.say(why ~= "" and why or changing.said_after(change))
		end
		--: is(done, doing.Done)
		local function can_install(program)
			--: is(program, Extensible)
			local own, there = shown, known.known_in(program)
			local installed = own and installed_in(program, own.shown_package.package_manifest.claimed_id)
			return own ~= nil and there ~= nil and not there.program_fixed and program.install_file ~= nil and program.file_ending == ENDING and not (installed and installed.extension_fixed)
		end
		--: is_function(can_install, { Extensible }, { Boolean })
		local function can_uninstall(program)
			--: is(program, Extensible)
			local own, there = shown, known.known_in(program)
			local installed = own and installed_in(program, own.shown_package.package_manifest.claimed_id)
			return there ~= nil and not there.program_fixed and program.remove_extension ~= nil and installed ~= nil and not installed.extension_fixed
		end
		--: is_function(can_uninstall, { Extensible }, { Boolean })
		local function install(program)
			--: is(program, Extensible)
			local own, confirm = shown, around.confirm
			local file = own and own.from_file
			if not own or not file or not confirm then return end
			local manifest = own.shown_package.package_manifest
			local name, installed = "“" .. manifest.claimed_name .. "”", installed_in(program, manifest.claimed_id)
			local about = {} --: is(about, List(String))
			if installed then about[#about + 1] = "It replaces version " .. (installed.extension_version or "unknown") .. "." end
			about[#about + 1] = manifest.can_do[1]
			local others = {} --: is(others, List(String))
			for _, id in ipairs(manifest.brought_ids) do others[#others + 1] = id end
			for _, id in ipairs(manifest.needed_ids) do others[#others + 1] = id end
			if #others > 0 then about[#about + 1] = program.app_name .. " also installs what is missing of these, from its marketplace: " .. table.concat(others, ", ") .. "." end
			about[#about + 1] = program.file_notice
			about[#about + 1] = program.afterwards
			confirm({ question = "Install " .. name .. " " .. manifest.claimed_version .. " in " .. program.app_name .. "?", about = table.concat(about, " "), yes = "Install", run = function()
				if is_changing then return end
				is_changing = true
				around.say("Installing " .. name .. " in " .. program.app_name .. "…")
				here.changes_extensions.install_from(program, file, manifest, done)
			end })
		end
		--: is_function(install, { Extensible }, {})
		local function uninstall(program)
			--: is(program, Extensible)
			local own, confirm = shown, around.confirm
			local installed = own and installed_in(program, own.shown_package.package_manifest.claimed_id)
			if not installed or not confirm then return end
			confirm(changing.ask_to_uninstall(program, { installed }, function()
				if is_changing then return end
				is_changing = true
				around.say("Uninstalling “" .. installed.extension_name .. "” from " .. program.app_name .. "…")
				here.changes_extensions.uninstall_from(program, installed, done)
			end))
		end
		--: is_function(uninstall, { Extensible }, {})
		-- With several apps, which one it is about is asked first.
		local function action(id, label, can, run)
			--: is(id, String); is(label, String); is(can, Function({ Extensible }, { Boolean })); is(run, Function({ Extensible }, {}))
			local fitting, choices, own = {}, {}, shown --: is(fitting, List(Extensible)); is(choices, List(invoking.Choice))
			if not own or not own.from_file or is_changing or not around.confirm then return nil end
			for _, program in ipairs(programs) do
				if can(program) then
					local installed = installed_in(program, own.shown_package.package_manifest.claimed_id)
					fitting[#fitting + 1] = program
					choices[#choices + 1] = { value = program.program_id, label = program.app_name, note = installed and "Version " .. (installed.extension_version or "unknown") .. " installed" or "Not installed" }
				end
			end
			local only = fitting[1]
			if not only then return nil end
			local needs = #fitting > 1 and { { name = "app", wants = "choice", label = label, choices = choices } } or {} --: is(needs, List(invoking.Param))
			local made = { id = id, needs = needs, run = function(given, context)
				context.finish()
				for _, program in ipairs(fitting) do if #fitting == 1 or given.app == program.program_id then return run(program) end end
			end } --: is(made, invoking.Action)
			return made
		end
		--: is_function(action, { String, String, Function({ Extensible }, { Boolean }), Function({ Extensible }, {}) }, { Optional(invoking.Action) })
		local function own_actions()
			noted:read("installed")
			local out = {} --: is(out, List(invoking.Action))
			out[#out + 1] = action("install_extension", "Install in", can_install, install)
			out[#out + 1] = action("uninstall_extension", "Uninstall from", can_uninstall, uninstall)
			return out
		end
		--: is_function(own_actions, {}, { List(invoking.Action) })
		local function said_of(program)
			--: is(program, Extensible)
			local own, there, trouble = shown, known.known_in(program), troubles[program.program_id]
			if trouble then return program.app_name .. ": " .. trouble end
			if not own or not there then return program.app_name .. ": Looking…" end
			local installed = installed_in(program, own.shown_package.package_manifest.claimed_id)
			local fixed = there.program_fixed or installed and installed.extension_fixed
			return program.app_name .. ": " .. (installed and "Version " .. (installed.extension_version or "unknown") .. " installed" or "Not installed") .. (fixed and ". Can't be changed here: " .. fixed .. "." or "")
		end
		--: is_function(said_of, { Extensible }, { String })

		read(function(why)
			if why then return told(nil, why) end
			local function part_of(one)
				--: is(one, thing.Thing)
				return { at = one.at, seen = one.seen, type = one.type, name = one.name .. ".md", value = {}, can = {} }
			end
			--: is_function(part_of, { thing.Thing }, { thing.Thing })
			local function hear_text(hear)
				--: is(hear, results.Told(String))
				hear(results.done(text))
			end
			--: is_function(hear_text, { results.Told(String) }, {})
			-- Not the address of the file: a path in the readme is one inside the extension, and would lead to what lies beside the .vsix file.
			local at = shown and shown.contents_at or around.at()
			local derived = { is_draft = false, is_derived = true, tried_background = around.tried_background, timers = around.timers, click = around.click, drag_of = around.drag_of, refuse = around.refuse, clock = around.clock, opens = around.opens,
				link_to = around.link_to, frame = around.frame, applied = nil, thing = part_of(around.thing), part = part_of(around.part), saved = around.saved, reach = around.reach, types = around.types, person = around.person, kept = around.kept,
				now_ms = around.now_ms, log = around.log, say = around.say, begins = function(hear) hear(results.done(text:sub(1, way.BEGINS))) end, read = hear_text, read_again = function(hear) read(function() hear_text(hear) end) end,
				replace = function(_, hear) hear(results.failed("An extension can't be edited here.")) end, note = around.note, label = around.label, key = around.key, sign = around.sign, at = function() return at end,
				follow = around.follow, follow_link = follow_link, add = around.add, put_in_trash = around.put_in_trash, seen = around.seen, small = around.small, small_again = around.small_again, did = around.did, keep = around.keep, copy = around.copy,
				copied = around.copied, edited = around.edited, run = around.run } --: is(derived, way.Around)
			document.open(derived, function(view)
				if not view then return told(nil, "") end
				local stop_following = nil --: is(stop_following, Optional(results.Running))
				local is_file = shown ~= nil and shown.from_file ~= nil
				if is_file then
					for _, program in ipairs(programs) do
						known.look_at(program, function(found)
							troubles[program.program_id] = found.is ~= "done" and results.why(found) or nil
							if not is_closed then noted:wrote("installed") end
						end)
					end
				end
				local follow = known.rows_of_all.follow_changes
				if follow then stop_following = follow({ heard = function() noted:wrote("installed") end, interrupted = function() end, started = function() end }) end
				local page, close, actions = view.page, view.close, view.actions
				view.page = function()
					noted:read("installed")
					local own = page()
					local top, buttons, sheet = {}, {}, own.look --: is(top, List(things.Thing)); is(buttons, List(things.Thing))
					if is_file then
						for _, program in ipairs(programs) do top[#top + 1] = { kind = "text", key = "in " .. program.program_id, look = sheet.path, text = said_of(program) } end
						if #programs == 0 then top[#top + 1] = { kind = "text", key = "no app", look = sheet.path, text = "No app found that this can be installed in." } end
						for _, one in ipairs(own_actions()) do
							buttons[#buttons + 1] = { kind = "button", key = one.id, look = sheet.choice, text = around.label(one.id), press = function() around.run(one.id, { around.thing }) end }
						end
						if #buttons > 0 then top[#top + 1] = { kind = "group", key = "extension buttons", look = sheet.both, children = buttons } end
					end
					for _, one in ipairs(own.top) do top[#top + 1] = one end
					return { title = own.title, look = own.look, top = top, main = own.main }
				end
				view.actions = function()
					local out = own_actions()
					for _, one in ipairs(actions()) do out[#out + 1] = one end
					return out
				end
				view.says = function() return is_gone and gone or nil end
				view.close = function(closed)
					is_closed = true
					if stop_following then stop_following.stop() end
					close(closed)
				end
				told(view, "")
			end)
		end)
	end
	--: is_function(show, { way.Around, Function({ results.Told(ShownExtension) }, {}), String, Function({ Optional(way.View), String }, {}) }, {})

	local function open_file(around, told)
		--: is(around, way.Around); is(told, Function({ Optional(way.View) }, {}))
		if kinds.ending(around.thing.name) ~= ENDING then return told(nil) end
		show(around, function(hear)
			local at = around.at()
			here.open_package(at, function(opened)
				if opened.is ~= "done" then return hear(opened) end
				packages.find_inside(opened.value.package_inside, function(found)
					if found.is ~= "done" then return hear(found) end
					packages.read(found.value, function(read)
						if read.is ~= "done" then return hear(read) end
						local whole_at = disk.inside_at_of(around.reach, thing.place(at))
						local own = { shown_package = read.value, contents_at = whole_at and thing.in_folder(around.reach, whole_at, "extension"), from_file = opened.value.package_file } --: is(own, ShownExtension)
						hear(results.done(own))
					end)
				end)
			end)
		end, "The file can't be read any more", function(view, why)
			-- It can still be opened as the archive that it is.
			if not view and why ~= "" then around.refuse("Can't show this as an extension: " .. why .. ".") end
			told(view)
		end)
	end
	--: is_function(open_file, { way.Around, Function({ Optional(way.View) }, {}) }, {})

	local function open_row(around, told)
		--: is(around, way.Around); is(told, Function({ Optional(way.View) }, {}))
		local place, key = thing.place_of(around.at())
		if place ~= list_at or not key then return told(nil) end
		show(around, function(hear)
			known.list_known_rows(function(rows)
				if rows.is ~= "done" then return hear(rows) end
				local found = known.extension_at(key)
				local folder = found and found.there_extension.extension_folder
				if not found then return hear(results.failed("it's no longer installed")) end
				if not folder then return hear(results.failed("its folder can't be read")) end
				packages.read(here.open_installed(folder), function(read)
					if read.is ~= "done" then return hear(read) end
					local own = { shown_package = read.value, contents_at = here.address_of_path(folder), from_file = nil } --: is(own, ShownExtension)
					hear(results.done(own))
				end)
			end)
		end, "No longer installed", function(view, why)
			if not view and why ~= "" then around.refuse("Can't open “" .. around.thing.name .. "”: " .. why .. ".") end
			told(view)
		end)
	end
	--: is_function(open_row, { way.Around, Function({ Optional(way.View) }, {}) }, {})

	local of_files = { id = "extension", shows = "files.file.File", open = open_file } --: is(of_files, way.Way)
	local of_rows = { id = "installed_extension", shows = ROW, open = open_row } --: is(of_rows, way.Way)
	return { of_files = of_files, of_rows = of_rows }
end
--: is_function(M.new, { ExtensionsHere, way.Way, String }, { ExtensionWays })

return M
