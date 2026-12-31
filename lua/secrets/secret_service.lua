-- secret_service(tools, service) -> the secrets.secrets.Secrets of a program that offers org.freedesktop.Secret.Service, such as GNOME Keyring, KWallet or KeePassXC: those of
-- its usual collection. service: that program, as dbus.service hands it out, and nothing else on the bus
--
-- It asks the person for the password itself, in a window of its own, so `open` never needs one; it waits as long as they do. Secrets come over the bus as they are ("plain"):
-- whoever can listen to all of a person's bus can ask for them just as well.
-- A name isn't unique there: another program can add one that is there already.
local results_from_bus_calls = require("services.results_from_bus_calls")
local collection_made = require("dbus.made.org_freedesktop_Secret_Collection")
local item_made = require("dbus.made.org_freedesktop_Secret_Item")
local prompt_made = require("dbus.made.org_freedesktop_Secret_Prompt")
local results = require("results")
local secrets = require("secrets.secrets")
local service_made = require("dbus.made.org_freedesktop_Secret_Service")
local services = require("dbus.service")
local values = require("dbus.variant_values")

local PATH, NONE = "/org/freedesktop/secrets", "/"
local OPTIONS = { timeout_ms = results_from_bus_calls.CALL_TIMEOUT_MS }
--: is(OPTIONS, services.CallOptions)
local KIND = "text/plain; charset=utf8"
-- What a program notes for itself about the notes.
local OF_PROGRAMS = "xdg:schema"

--: local Steps = results.OperationSequence

return function(tools, service)
	--: is(tools, results.EventLoop)
	--: is(service, services.Service)
	local main = service.object(PATH)

	-- Something that is only done once the person has answered. prompt: "/" if there is nothing to answer.
	local function answered(steps, prompt, fail, next_)
		--: is(steps, Steps)
		--: is(prompt, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		if prompt == NONE then return next_() end
		local asking, is_over = service.object(prompt), false
		local stop_hearing, stop_watching = function() end, function() end
		local function finish(then_)
			--: is(then_, Function({}, {}))
			--: returns()
			if is_over then return end
			is_over = true
			stop_hearing()
			stop_watching()
			then_()
		end
		stop_hearing = prompt_made.hear.Completed(asking, function(signal, problem)
			finish(function()
				if not signal then return fail(results_from_bus_calls.error_result_from_problem(problem, false)) end
				if signal.dismissed then return fail(results.failed("the request to unlock it was dismissed")) end
				next_()
			end)
		end)
		-- No signal comes from a program that has gone.
		stop_watching = asking.subscribe_to_availability(function(is_there) if not is_there then finish(function() fail({ discriminator = "not now", error_message = "the program that keeps them has ended", retry_after_ms = nil }) end) end end)
		prompt_made.call.Prompt(asking, "", OPTIONS, function(answer, problem)
			if not answer then finish(function() fail(results_from_bus_calls.error_result_from_problem(problem, false)) end) end
		end)
		steps.set_current_operation({ cancel = function()
			finish(function()
				prompt_made.call.Dismiss(asking, OPTIONS, function() end)
				fail({ discriminator = "stopped" })
			end)
		end })
	end

	local function with_session(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ String }, {}))
		--: returns()
		results_from_bus_calls.run_call(steps, false, function(done) return service_made.call.OpenSession(main, "plain", values.variant("s", values.text("")), OPTIONS, done) end, fail, function(answer) next_(answer.result) end)
	end
	local function closed(password, session)
		--: is(password, String)
		--: is(session, String)
		--: returns(item_made.Struct_oayays)
		return { item1 = session, item2 = "", item3 = password, item4 = KIND }
	end

	local function secret_of(path, name)
		--: is(path, String)
		--: is(name, String)
		--: returns(secrets.Secret)
		local item = service.object(path)
		return { name = name, find_notes = function(told)
			local steps = results.create_operation_sequence()
			results_from_bus_calls.run_call(steps, false, function(done) return item_made.read.Attributes(item, OPTIONS, done) end, told, function(attributes)
				local notes = {} --: is(notes, List(secrets.Note))
				for own, content in pairs(attributes) do if own ~= OF_PROGRAMS then notes[#notes + 1] = { name = own, content = content } end end
				table.sort(notes, function(a, b) return a.name < b.name end)
				told(results.success(notes))
			end)
			return steps.operation
		end, read_secret = function(told)
			local steps = results.create_operation_sequence()
			with_session(steps, told, function(session)
				results_from_bus_calls.run_call(steps, false, function(done) return item_made.call.GetSecret(item, session, OPTIONS, done) end, told, function(answer)
					local content = { password = answer.secret.item3 } --: is(content, secrets.KeptSecret)
					told(results.success(content))
				end)
			end)
			return steps.operation
		end, replace_secret = function(new, told)
			local steps = results.create_operation_sequence()
			with_session(steps, told, function(session)
				results_from_bus_calls.run_call(steps, true, function(done) return item_made.call.SetSecret(item, closed(new.password, session), OPTIONS, done) end, told, function() told(results.success_without_value) end)
			end)
			return steps.operation
		end, remove = function(told)
			local steps = results.create_operation_sequence()
			results_from_bus_calls.run_call(steps, true, function(done) return item_made.call.Delete(item, OPTIONS, done) end, told, function(answer)
				answered(steps, answer.Prompt, told, function() told(results.success_without_value) end)
			end)
			return steps.operation
		end }
	end

	local function opened(path)
		--: is(path, String)
		--: returns(secrets.OpenSecrets)
		local collection = service.object(path)
		local function look(steps, fail, next_)
			--: is(steps, Steps)
			--: is(fail, Function({ results.ErrorResult }, {}))
			--: is(next_, Function({ List(secrets.Secret) }, {}))
			--: returns()
			results_from_bus_calls.run_call(steps, false, function(done) return collection_made.read.Items(collection, OPTIONS, done) end, fail, function(paths)
				local all, at = {}, 0
				--: is(all, List(secrets.Secret))
				local function next_one()
					--: returns()
					at = at + 1
					local own = paths[at]
					if not own then return next_(all) end
					results_from_bus_calls.run_call(steps, false, function(done) return item_made.read.Label(service.object(own), OPTIONS, done) end, function(trouble)
						-- Gone since then.
						if trouble.discriminator == "failed" then next_one() else fail(trouble) end
					end, function(name)
						all[#all + 1] = secret_of(own, name)
						next_one()
					end)
				end
				next_one()
			end)
		end
		return { list = function(told)
			local steps = results.create_operation_sequence()
			look(steps, told, function(all) told(results.success(all)) end)
			return steps.operation
		end, add = function(new, told)
			local steps = results.create_operation_sequence()
			look(steps, told, function(all)
				for _, one in ipairs(all) do if one.name == new.name then return told(results.failed("there is already a secret with this name: " .. new.name)) end end
				local notes = {} --: is(notes, List(values.Value))
				for i, one in ipairs(new.notes) do notes[i] = values.items({ values.text(one.name), values.text(one.content) }) end
				with_session(steps, told, function(session)
					local closed_for_new = { item1 = session, item2 = "", item3 = new.password, item4 = KIND } --: is(closed_for_new, collection_made.Struct_oayays)
					local about = { [item_made.NAME .. ".Label"] = values.variant("s", values.text(new.name)), [item_made.NAME .. ".Attributes"] = values.variant("a{ss}", values.items(notes)) }
					results_from_bus_calls.run_call(steps, true, function(done) return collection_made.call.CreateItem(collection, about, closed_for_new, false, OPTIONS, done) end, told, function(answer)
						answered(steps, answer.prompt, told, function()
							if answer.item == NONE then return told({ discriminator = "unclear", error_message = "it doesn't say where the secret is now" }) end
							told(results.success(secret_of(answer.item, new.name)))
						end)
					end)
				end)
			end)
			return steps.operation
		end, lock = function(told)
			local steps = results.create_operation_sequence()
			results_from_bus_calls.run_call(steps, true, function(done) return service_made.call.Lock(main, { path }, OPTIONS, done) end, told, function(answer)
				answered(steps, answer.Prompt, told, function() told(results.success_without_value) end)
			end)
			return steps.operation
		end }
	end

	return { open = function(told)
		--: is(told, results.ResultCallback(secrets.Opening))
		local steps = results.create_operation_sequence()
		results_from_bus_calls.run_call(steps, false, function(done) return service_made.call.ReadAlias(main, "default", OPTIONS, done) end, told, function(alias)
			local path = alias.collection
			if path == NONE then return told(results.failed("nothing is kept there yet")) end
			results_from_bus_calls.run_call(steps, false, function(done) return service_made.call.Unlock(main, { path }, OPTIONS, done) end, told, function(answer)
				answered(steps, answer.prompt, told, function()
					local open = { discriminator = "open", secrets = opened(path) } --: is(open, secrets.AreOpen)
					told(results.success(open))
				end)
			end)
		end)
		return steps.operation
	end }
end
