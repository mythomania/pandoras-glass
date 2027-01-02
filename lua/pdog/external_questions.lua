-- What other programs ask the person through this one (docs/asking.md). An ask is about one thing, by its path, and is shown with that thing's ordinary window. It ends once:
-- the person accepts or gives up, closes the window, or whoever asked is gone.
--
--   asks.new(options) -> Asks
--     path_of(at): the path of the thing there, or nil. read_file(path). place_text(path): a folder's path as people read it, such as with "~"
--     forget(own): what its window keeps of unsaved changes is in the thing now, so none of it is to come back
--     is_answered_with_exported_file(path): the thing's own file isn't what the asker gets, as of an unsaved screenshot, which is stored in a format that few programs read. Its unsaved changes stay
--       unsaved, and the asker gets what export_file(path, own, on_exported) makes: on_exported({ path, content }, ""), or on_exported(nil, why). own: with the unsaved changes that this window
--       shows; nil: without them
--     changed(): an ask began or ended, or something that is said about one is different. now_unix_seconds, now_ms, wake: as in linux.system
--   Asker: whoever started the action, as pdog.startup.action_results has it. input(): what it had on its standard input, or nil
--     who(): the program that it is, as the system says, or nil while or if that isn't known. known(heard): heard() once who() says something
--     gone(heard): heard() once it doesn't wait any more. finish(status, text): its result, as pdog.open_requests's EXIT; only the first one counts
--   Asks:
--     begin(path, name, how, asker) -> the Ask, or nil and why there can't be one. how.shows: nothing is asked, the thing is only shown, and nobody waits
--       how.returns: "path" or "content". how.closing: what closing the window means: "ends", "waits", "accepts" or "gives up"
--     row(at) -> what the window of the thing there shows of its ask (thing_window's Asking), or nil
--     closed(own, go_on): its window is gone, by the person. go_on(): its view isn't needed any more
--     seen(at): its window has been in front
--     list() -> what waits for the person, oldest first
local starts = require("pdog.open_requests")
local thing_windows = require("pdog.resource_window")

local M = {}

--: local Own = thing_windows.ResourceWindow
--: Who = { name = String, directory = Optional(String) }
local Asker = {} --: is_interface(Asker)
function Asker.input()
	--: returns(Optional(String))
end
function Asker.who()
	--: returns(Optional(Who))
end
function Asker.known(on_asker_identified)
	--: is(on_asker_identified, Function({}, {}))
	--: returns()
end
function Asker.gone(on_asker_gone)
	--: is(on_asker_gone, Function({}, {}))
	--: returns()
end
function Asker.finish(exit_status, result_text)
	--: is(exit_status, Number); is(result_text, String)
	--: returns()
end
-- is_new: the thing was made for this ask, and isn't something that the asker handed in
-- writes_to: the path that the asker named, where nothing was: the thing is a draft, and accepting writes it there and drops the draft
--: How = {
--:   shows = Boolean,
--:   question = Optional(String),
--:   returns = String,
--:   closing = String,
--:   is_new = Boolean,
--:   writes_to = Optional(String),
--: }
-- since: when it began (Unix time). is_gone: nobody waits for it any more. is_settling: it was accepted, and what isn't saved is being written
-- was_seen: of one that only shows: its window has been in front
--: Ask = {
--:   path = String,
--:   name = String,
--:   how = How,
--:   asker = Asker,
--:   since = Number,
--:   is_gone = Boolean,
--:   is_settling = Boolean,
--:   was_seen = Boolean,
--: }
--: ExportedFile = { exported_file_path = String, exported_file_content = String }
--: Options = {
--:   path_of = Function({ String }, { Optional(String) }),
--:   read_file = Function({ String }, { Optional(String), Optional(String) }),
--:   place_text = Function({ String }, { String }),
--:   forget = Function({ Own }, {}),
--:   is_answered_with_exported_file = Function({ String }, { Boolean }),
--:   export_file = Function({ String, Optional(Own), Function({ Optional(ExportedFile), String }, {}) }, {}),
--:   write_out = Function({ String, String }, { Optional(String) }),
--:   changed = Function({}, {}),
--:   now_unix_seconds = Function({}, { Number }),
--:   now_ms = Function({}, { Number }),
--:   wake = Function({ Function({}, {}), Optional(Number) }, {}),
--: }
--: is_data_type(Options)
--: Asks = {
--:   begin = Function({ String, String, How, Asker }, { Optional(Ask), Optional(String) }),
--:   row = Function({ String }, { Optional(thing_windows.Asking) }),
--:   closed = Function({ Own, Function({}, {}) }, {}),
--:   seen = Function({ String }, {}),
--:   list = Function({}, { List(Ask) }),
--:   says = Function({ Ask }, { String }),
--: }

M.RETURNS = { path = true, content = true } --: is(M.RETURNS, Set(String))
M.CLOSING = { ends = true, waits = true, accepts = true, ["gives up"] = true } --: is(M.CLOSING, Set(String))

-- A view that saves by an action of its own doesn't tell when the file is written. So long accepting waits for it, and so often it looks (ms).
local SAVED_WITHIN_MS, LOOK_MS = 10000, 50

-- "git, in ~/notes," or "Another program".
function M.who_text(ask, place_text)
	--: is(ask, Ask); is(place_text, Function({ String }, { String }))
	--: returns(String)
	local who = ask.asker.who()
	if not who then return "Another app" end
	local directory = who.directory
	return who.name .. (directory and ", in " .. place_text(directory) .. "," or "")
end

function M.new(o)
	--: is(o, Options)
	--: returns(Asks)
	local by_path, order = {}, {} --: is(by_path, Map(String, Ask)); is(order, List(Ask))
	local function drop(ask)
		--: is(ask, Ask)
		--: returns()
		if by_path[ask.path] == ask then by_path[ask.path] = nil end
		for i, one in ipairs(order) do if one == ask then table.remove(order, i) break end end
		o.changed()
	end
	-- The thing as it is in its file now: its path, or all of it. Accepted, something for a path where nothing was is written there first. own: see export_file above.
	-- told(nil), or told(why): then nothing is answered.
	local function finish(ask, status, own, told)
		--: is(ask, Ask); is(status, Number); is(own, Optional(Own)); is(told, Function({ Optional(String) }, {}))
		--: returns()
		if o.is_answered_with_exported_file(ask.path) then
			ask.is_settling = true
			if own then own.show_message("Creating a PNG file…") end
			o.changed()
			return o.export_file(ask.path, own, function(exported, why)
				ask.is_settling = false
				if by_path[ask.path] ~= ask then return told(nil) end
				if not exported then
					o.changed()
					return told(why)
				end
				ask.asker.finish(status, ask.how.returns == "content" and exported.exported_file_content or exported.exported_file_path .. "\n")
				drop(ask)
				told(nil)
			end)
		end
		local to = ask.how.writes_to
		local text = (to or ask.path) .. "\n"
		if ask.how.returns == "content" then text = o.read_file(ask.path) or "" end
		if to and status == starts.EXIT.accepted then
			local why = o.write_out(ask.path, to)
			if why then return told(why) end
		end
		ask.asker.finish(status, text)
		drop(ask)
		told(nil)
	end
	-- told(nil) once nothing of it is unsaved, or told(why it can't be saved).
	local function settle(ask, own, told)
		--: is(ask, Ask); is(own, Own); is(told, Function({ Optional(String) }, {}))
		--: returns()
		if not own.is_unsaved() or o.is_answered_with_exported_file(ask.path) then return told(nil) end
		ask.is_settling = true
		local function tell(why)
			--: is(why, Optional(String))
			--: returns()
			ask.is_settling = false
			told(why)
		end
		own.write_out(function(why, is_there)
			if why then return tell(why) end
			if is_there then
				o.forget(own)
				return tell(nil)
			end
			local until_ms = o.now_ms() + SAVED_WITHIN_MS
			local function look()
				if not own.is_unsaved() then return tell(nil) end
				if o.now_ms() > until_ms then return tell("the changes weren't saved") end
				o.wake(look, o.now_ms() + LOOK_MS)
			end
			look()
		end)
	end
	local function says(ask)
		--: is(ask, Ask)
		--: returns(String)
		local who, has_who = M.who_text(ask, o.place_text), ask.asker.who() ~= nil
		if ask.is_gone then return has_who and who .. " asked and has exited" or "The app that asked has exited" end
		return who .. (ask.how.shows and " shows this" or " asks")
	end
	local out = { begin = function(path, name, how, asker)
		--: is(path, String); is(name, String); is(how, How); is(asker, Asker)
		local before = by_path[path]
		-- One that nobody waits for, or that only shows, gives way.
		if before and not before.is_gone and not before.how.shows then return nil, "“" .. name .. "” is already being asked about by another app." end
		if before then drop(before) end
		local ask = { path = path, name = name, how = how, asker = asker, since = o.now_unix_seconds(), is_gone = false, is_settling = false, was_seen = false } --: is(ask, Ask)
		by_path[path], order[#order + 1] = ask, ask
		asker.known(o.changed)
		asker.gone(function()
			if by_path[path] ~= ask then return end
			ask.is_gone = true
			o.changed()
		end)
		if how.shows then asker.finish(starts.EXIT.accepted, "") end
		o.changed()
		return ask, nil
	end, row = function(at)
		--: is(at, String)
		local path = o.path_of(at)
		local ask = path and by_path[path]
		if not ask then return nil end
		local row = { says = says(ask), question = ask.how.question, is_new = ask.how.is_new, can_answer = not ask.is_gone and not ask.how.shows and not ask.is_settling, accept = function(own)
			--: is(own, Own)
			if by_path[ask.path] ~= ask or ask.is_gone or ask.is_settling then return end
			settle(ask, own, function(why)
				if why then return own.show_message("Not accepted: " .. why .. ".") end
				if by_path[ask.path] ~= ask then return end
				finish(ask, starts.EXIT.accepted, own, function(trouble)
					if trouble then return own.show_message("Not accepted: " .. trouble .. ".") end
					own.close()
				end)
			end)
		end, give_up = function(own)
			--: is(own, Own)
			if by_path[ask.path] ~= ask or ask.is_gone or ask.is_settling then return end
			ask.asker.finish(starts.EXIT.given_up, "")
			drop(ask)
			own.close()
		end } --: is(row, thing_windows.Asking)
		return row
	end, closed = function(own, go_on)
		--: is(own, Own); is(go_on, Function({}, {}))
		local path = o.path_of(own.resource.address)
		local ask = path and by_path[path]
		if not ask then return go_on() end
		local closing = ask.how.closing
		if ask.is_gone or ask.how.shows then drop(ask)
		elseif closing == "gives up" then
			ask.asker.finish(starts.EXIT.given_up, "")
			drop(ask)
		elseif closing == "accepts" then
			-- What can't be saved is as it was closed: neither answer.
			return settle(ask, own, function(why)
				if by_path[ask.path] ~= ask then return go_on() end
				local function finish_as_closed()
					--: returns()
					finish(ask, starts.EXIT.closed, nil, function() go_on() end)
				end
				if why then return finish_as_closed() end
				finish(ask, starts.EXIT.accepted, own, function(trouble) if trouble then finish_as_closed() else go_on() end end)
			end)
		elseif closing ~= "waits" then finish(ask, starts.EXIT.closed, nil, function(why)
			-- Nobody is left who could do something about it, and the asker mustn't wait forever.
			if not why or by_path[ask.path] ~= ask then return end
			ask.asker.finish(starts.EXIT.closed, "")
			drop(ask)
		end) end
		go_on()
	end, seen = function(at)
		--: is(at, String)
		local path = o.path_of(at)
		local ask = path and by_path[path]
		if not ask or ask.was_seen then return end
		ask.was_seen = true
		o.changed()
	end, list = function()
		local all = {} --: is(all, List(Ask))
		for _, one in ipairs(order) do if not one.is_gone and not (one.how.shows and one.was_seen) then all[#all + 1] = one end end
		return all
	end, says = says } --: is(out, Asks)
	return out
end

return M
