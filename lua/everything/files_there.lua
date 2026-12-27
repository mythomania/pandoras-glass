-- everything.doing's Files, for what is on another computer, which does it there (everything.remote_files).
--
--   files_there(reach, files_at, removed_at) -> Files. files_at: the address of the RemoteFiles. removed_at: of the folder with what they have moved to the trash
local texts = require("unicode.texts")
local doing = require("everything.doing")
local json = require("web.json")
local reaching = require("everything.reach")
local results = require("results")
local thing = require("everything.thing")
local values = require("web.values")

--: local Json = json.Json

local function object(fields)
	--: is(fields, Map(String, Json))
	return { is = "object", fields = fields }
end
--: is_function(object, { Map(String, Json) }, { Json })

return function(reach, files_at, removed_at)
	--: is(reach, reaching.Reach); is(files_at, String); is(removed_at, String)
	-- A folder as a parameter, which needs the address with the version.
	local function given_folder(at, told)
		--: is(at, String); is(told, Function({ Optional(Json), String }, {}))
		reach.find(at, function(found)
			if found.is ~= "done" then return told(nil, results.why(found)) end
			told(object({ at = found.value.at }), "")
		end)
	end
	--: is_function(given_folder, { String, Function({ Optional(Json), String }, {}) }, {})

	local function put_in_trash(one, told)
		--: is(one, thing.Thing); is(told, doing.Put)
		local folder_at, name = thing.place_of(one.at)
		if not folder_at or not name then return told(nil, "Only items in a folder can be moved to the trash.") end
		given_folder(folder_at, function(folder, why)
			if folder == nil then return told(nil, why) end
			reach.call(files_at, "put_in_trash", object({ folder = folder, name = name, told_by = thing.told_by(one) or "" }), function(put)
				if put.is ~= "done" then return told(nil, results.why(put)) end
				told(thing.in_folder(reach, removed_at, values.text(values.fields(put.value.value).name)), "")
			end)
		end)
	end
	--: is_function(put_in_trash, { thing.Thing, doing.Put }, {})

	local function copy(one, folder_at, name, told)
		--: is(one, thing.Thing); is(folder_at, String); is(name, String); is(told, doing.Copied)
		local from_at, own_name = thing.place_of(one.at)
		if not from_at or not own_name then return nil end
		local steps = results.steps_with_progress()
		given_folder(from_at, function(from, why)
			if from == nil then return told(why, {}, nil) end
			given_folder(thing.place(folder_at), function(to, trouble)
				if to == nil then return told(trouble, {}, nil) end
				if steps.is_stopped() then return told("Copying was stopped.", {}, nil) end
				local running = reach.call(files_at, "copy", object({ folder = from, name = own_name, told_by = thing.told_by(one) or "", to = to, to_name = name }), function(copied)
					local losses = {} --: is(losses, List(results.Loss))
					if copied.is ~= "done" then return told(results.why(copied), losses, name .. ".part") end
					for _, each in ipairs(values.items(values.fields(copied.value.value).losses)) do
						local f = values.fields(each)
						local loss = { what = values.text(f.what), why = values.text(f.why) } --: is(loss, results.Loss)
						losses[#losses + 1] = loss
					end
					told(nil, losses, nil)
				end)
				local follow = running.follow_progress
				if follow then follow(steps.tell_progress) end
				steps.now(running)
			end)
		end)
		return steps.running
	end
	--: is_function(copy, { thing.Thing, String, String, doing.Copied }, { Optional(results.Running) })

	local files = { trashed = function() return nil end, key = function(at) return at end, is_in_trash = function(at) return texts.starts(at, removed_at .. "/") end, put_in_trash = put_in_trash, put_back = function(one, folder_at, name, told)
		given_folder(folder_at, function(folder, why)
			if folder == nil then return told(why) end
			reach.call(one.seen, "move_to", object({ folder = folder, name = name }), function(moved) told(moved.is ~= "done" and results.why(moved) or nil) end)
		end)
	end, keep_in_trash = function(_, _, told) told("The content can't be moved to the trash from here.") end, inside_at = function() return nil end, copy = copy, carry = function() return nil end } --: is(files, doing.Files)
	return files
end
