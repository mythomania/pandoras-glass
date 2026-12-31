-- keepass_secrets({ tools, program, place, database }) -> the secrets.secrets.Secrets in a KeePass database. program: keepassxc-cli, as linux.commands opens it; place: where it runs;
-- database: the Place of the file, with write access
--
-- Whoever has opened them has the password in memory, and each command gets it anew: nothing keeps the database open. So lock makes this one forget it; other programs that have opened
-- the same file still have what they have read. A secret in a group is called "GROUP/NAME". The notes are the fields that each entry has. What is removed goes to the recycle bin
-- of the database, whose content isn't listed. A name that doesn't begin with "/" would find entries in there, too, so it always does. A database that also needs a key file or a device: not built.
local commands = require("commands.process_runner")
local keepass = require("commands.made.keepassxc_cli")
local places = require("commands.path_capabilities")
local results = require("results")
local running = require("repositories.command_queue")
local secrets = require("secrets.secrets")

--: Options = { tools = results.EventLoop, program = commands.Program, place = places.PathCapability, database = places.PathCapability }

local NOTES = { "UserName", "URL", "Notes" }
local BIN = "Recycle Bin/"
-- What stands where a group has nothing in it, in the language that LC_ALL says.
local NONE = "[empty]"
local WRONG = "Invalid credentials"

return function(options)
	--: is(options, Options)
	local tools, database = options.tools, options.database
	local runner = running.new({ event_loop = tools, program = options.program, working_directory = options.place, environment = { "QT_QPA_PLATFORM=offscreen" }, is_busy_message = function() return false end })

	local function secrets_with(password)
		--: is(password, String)
		--: returns(secrets.OpenSecrets)
		local is_locked = false
		local function run(steps, call, is_change, more, fail, next_)
			--: is(steps, results.OperationSequence)
			--: is(more, String)
			--: is(is_change, Boolean)
			--: is(fail, Function({ results.ErrorResult }, {}))
			--: is(next_, Function({ String }, {}))
			--: returns()
			if is_locked then return tools.schedule(function() fail(results.failed("it was locked")) end, tools.now_ms()) end
			running.ask(runner, steps, call, { has_side_effects = is_change, input = password .. "\n" .. more, environment = nil, network = false }, function(trouble)
				if trouble.discriminator ~= "failed" then return fail(trouble) end
				-- What it asks for comes first, then why it didn't work.
				fail(results.failed((trouble.error_message:gsub("^Enter password[^\n]*: ?\n?", ""))))
			end, function(output) next_(output) end)
		end

		local function secret_of(name)
			--: is(name, String)
			--: returns(secrets.Secret)
			return { name = name, find_notes = function(told)
				local steps, notes, at = results.create_operation_sequence(), {}, 0
				--: is(notes, List(secrets.Note))
				-- One by one, as a note can have lines.
				local function next_one()
					--: returns()
					at = at + 1
					local own = NOTES[at]
					if not own then return told(results.success(notes)) end
					run(steps, keepass.show.call({ keepass.show.attributes(own), keepass.show.path(database), keepass.show.text("/" .. name) }), false, "", told, function(output)
						local content = output:gsub("\n$", "")
						if content ~= "" then notes[#notes + 1] = { name = own, content = content } end
						next_one()
					end)
				end
				next_one()
				return steps.operation
			end, read_secret = function(told)
				local steps = results.create_operation_sequence()
				run(steps, keepass.show.call({ keepass.show.attributes("Password"), keepass.show.path(database), keepass.show.text("/" .. name) }), false, "", told, function(output)
					local content = { password = (output:gsub("\n$", "")) } --: is(content, secrets.KeptSecret)
					told(results.success(content))
				end)
				return steps.operation
			end, replace_secret = function(new, told)
				if new.password:find("[\r\n]") then return results.deliver_later(tools, told, results.failed("a password can't have several lines here")) end
				local steps = results.create_operation_sequence()
				run(steps, keepass.edit.call({ keepass.edit.password_prompt(), keepass.edit.path(database), keepass.edit.text("/" .. name) }), true, new.password .. "\n", told, function() told(results.success_without_value) end)
				return steps.operation
			end, remove = function(told)
				local steps = results.create_operation_sequence()
				run(steps, keepass.rm.call({ keepass.rm.path(database), keepass.rm.text("/" .. name) }), true, "", told, function() told(results.success_without_value) end)
				return steps.operation
			end }
		end

		return { list = function(told)
			local steps = results.create_operation_sequence()
			run(steps, keepass.ls.call({ keepass.ls.recursive(), keepass.ls.flatten(), keepass.ls.path(database) }), false, "", told, function(output)
				local all = {} --: is(all, List(secrets.Secret))
				for line in output:gmatch("[^\n]+") do
					if not line:find("/$") and line:sub(1, #BIN) ~= BIN and line ~= NONE and line:sub(-#NONE - 1) ~= "/" .. NONE then all[#all + 1] = secret_of(line) end
				end
				told(results.success(all))
			end)
			return steps.operation
		end, add = function(new, told)
			local steps, arguments = results.create_operation_sequence(), { keepass.add.password_prompt() }
			for _, note in ipairs(new.notes) do
				if note.name == "UserName" then arguments[#arguments + 1] = keepass.add.username(note.content)
				elseif note.name == "URL" then arguments[#arguments + 1] = keepass.add.url(note.content)
				elseif note.name == "Notes" then arguments[#arguments + 1] = keepass.add.notes(note.content)
				else return results.deliver_later(tools, told, results.failed("this can't be noted here: " .. note.name)) end
			end
			if new.password:find("[\r\n]") then return results.deliver_later(tools, told, results.failed("a password can't have several lines here")) end
			arguments[#arguments + 1] = keepass.add.path(database)
			arguments[#arguments + 1] = keepass.add.text("/" .. new.name)
			run(steps, keepass.add.call(arguments), true, new.password .. "\n", told, function() told(results.success(secret_of(new.name))) end)
			return steps.operation
		end, lock = function(told)
			is_locked, password = true, ""
			return results.deliver_later(tools, told, results.success_without_value)
		end }
	end

	local function ask(is_first)
		--: is(is_first, Boolean)
		--: returns(secrets.NeedsPassword)
		return { discriminator = "needs password", is_first = is_first, go_on = function(given, told)
			--: is(given, secrets.KeptSecret)
			--: is(told, results.ResultCallback(secrets.Opening))
			local own = secrets_with(given.password)
			return own.list(function(result)
				if result.discriminator == "failed" and result.error_message:find(WRONG, 1, true) then return told(results.success(ask(false))) end
				if result.discriminator ~= "done" then return told(result) end
				local open = { discriminator = "open", secrets = own } --: is(open, secrets.AreOpen)
				told(results.success(open))
			end)
		end }
	end
	return { open = function(told)
		--: is(told, results.ResultCallback(secrets.Opening))
		local needed = ask(true) --: is(needed, secrets.Opening)
		return results.deliver_later(tools, told, results.success(needed))
	end }
end
