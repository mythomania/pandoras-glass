-- wlr_screens(tools, reach) -> the screens.screens.Screens of a Wayland compositor with zwlr_output_manager_v1, as Sway, Hyprland, river, niri and labwc have it. reach: to its socket
-- (linux.socket_files)
--
-- Whether a screen is asleep is told by zwlr_output_power_manager_v1, where the compositor has it. Only one program at a time gets to know that and to change it, so `follow` doesn't ask: it would
-- keep every other from turning screens off. Its screens have no is_asleep, and list has none for one that another program holds.
--
-- Each call has a connection of its own. The numbers by which the compositor knows whether somebody else has changed the screens since hold for all connections.
-- It is told that something about the arrangement can't be shown, but not what.
local results = require("results")
local screens = require("screens.screens")
local streams = require("net.streams")
local turns = require("screens.output_transforms")
local wire = require("wayland.wire_format")

-- wlr-output-management-unstable-v1.xml, version 4: what is said to an object, and what it says, by their numbers.
local INTERFACE, VERSION = "zwlr_output_manager_v1", 4
-- New ones have to be made in this order.
local DISPLAY, REGISTRY, ALL_TOLD = 1, 2, 3
-- wayland.xml, wl_output, version 4: event `name`. wlr-output-power-management-unstable-v1.xml, version 1
local OUTPUT, NAME = "wl_output", 4
local POWER, GET_POWER, SET_POWER = "zwlr_output_power_manager_v1", 0, 0
local SAY = { create = 0, enable = 0, disable = 1, apply = 2, test = 3, set_mode = 0, set_size = 1, set_position = 2, set_turn = 3, set_scale = 4 }
local HEARD_OF_CONFIGURATION = { [0] = "succeeded", "failed", "cancelled" }
--: is(HEARD_OF_CONFIGURATION, Map(Number, String))
local PATIENCE_MS, AGAIN_MS = 10000, 2000
local MM_UNKNOWN = 0

--: Mode = { id = Number, width = Number, height = Number, refresh_rate_millihertz = Number }
--: Head = { id = Number, name = String, make = String, model = String, width_mm = Number, height_mm = Number, modes = List(Mode), is_on = Boolean, mode_id = Optional(Number), x = Number, y = Number, turn = Number, scale = Number }
-- close(): nothing is heard after it. new(heard) -> the number of a new object. say(object, number, content)
--: Connection = { close = Function({}, {}), new = Function({ Function({ Number, String }, {}) }, { Number }), say = Function({ Number, Number, String }, {}), heads = List(Head), powers = List(Power), manager = Function({}, { Number }) }
-- number: how the compositor calls the screen. is_on: false while it's asleep, nil as long as it hasn't been said
--: Power = { id = Number, number = Number, name = String, is_on = Optional(Boolean) }
--: Hearing = { arranged = Function({ Connection, Number }, {}), ended = Function({ String, Boolean }, {}) }

-- hearing: arranged(connection, serial): all is known, now and after each change. ended(why, is_refused): is_refused: it can't do this or didn't like what it was told
local function connect(tools, reach, wants_powers, hearing)
	--: is(tools, results.EventLoop)
	--: is(reach, streams.Connector)
	--: is(wants_powers, Boolean)
	--: is(hearing, Hearing)
	--: returns(Connection)
	local input, link, is_closed, last = "", nil, false, ALL_TOLD
	--: is(link, Optional(streams.Link))
	local handlers = {} --: is(handlers, Map(Number, Function({ Number, String }, {})))
	local heads = {} --: is(heads, List(Head))
	local powers = {} --: is(powers, List(Power))
	local manager, power_manager, serial = 0, 0, nil
	--: is(serial, Optional(Number))
	local cancel = function() end
	--: is(cancel, Function({}, {}))
	local function close()
		is_closed = true
		cancel()
		local own = link
		if own then own:close() end
	end
	local function finish(error_message, is_refused)
		--: is(error_message, String)
		--: is(is_refused, Boolean)
		--: returns()
		if is_closed then return end
		close()
		hearing.ended(error_message, is_refused)
	end
	local function say(object, number, content)
		--: is(object, Number)
		--: is(number, Number)
		--: is(content, String)
		--: returns()
		local own = link
		if own then own:send(wire.u32(object) .. wire.u32((8 + #content) * 65536 + number) .. content) end
	end
	local function new(callback)
		--: is(callback, Function({ Number, String }, {}))
		--: returns(Number)
		last = last + 1
		handlers[last] = callback
		return last
	end
	local connection = { close = close, new = new, say = say, heads = heads, powers = powers, manager = function() return manager end } --: is(connection, Connection)

	local function drop(id)
		--: is(id, Number)
		--: returns()
		handlers[id] = nil
		for i, head in ipairs(heads) do
			if head.id == id then
				table.remove(heads, i)
				return
			end
		end
	end
	local function hear_mode(head, id)
		--: is(head, Head)
		--: is(id, Number)
		--: returns()
		local mode = { id = id, width = 0, height = 0, refresh_rate_millihertz = 0 } --: is(mode, Mode)
		head.modes[#head.modes + 1] = mode
		handlers[id] = function(number, content)
			if number == 0 then mode.width, mode.height = wire.read_i32(content, 0), wire.read_i32(content, 4)
			elseif number == 1 then mode.refresh_rate_millihertz = wire.read_i32(content, 0)
			elseif number == 3 then
				handlers[id] = nil
				for i, one in ipairs(head.modes) do if one == mode then table.remove(head.modes, i) break end end
			end
		end
	end
	local function hear_head(id)
		--: is(id, Number)
		--: returns()
		local head = { id = id, name = "", make = "", model = "", width_mm = MM_UNKNOWN, height_mm = MM_UNKNOWN, modes = {}, is_on = false, mode_id = nil, x = 0, y = 0, turn = 0, scale = 1 }
		--: is(head, Head)
		heads[#heads + 1] = head
		handlers[id] = function(number, content)
			if number == 0 then head.name = wire.read_string(content, 0)
			elseif number == 2 then head.width_mm, head.height_mm = wire.read_i32(content, 0), wire.read_i32(content, 4)
			elseif number == 3 then hear_mode(head, wire.read_u32(content, 0))
			elseif number == 4 then head.is_on = wire.read_i32(content, 0) ~= 0
			elseif number == 5 then head.mode_id = wire.read_u32(content, 0)
			elseif number == 6 then head.x, head.y = wire.read_i32(content, 0), wire.read_i32(content, 4)
			elseif number == 7 then head.turn = wire.read_i32(content, 0)
			elseif number == 8 then head.scale = wire.read_fixed(content, 0)
			elseif number == 9 then drop(id)
			elseif number == 10 then head.make = wire.read_string(content, 0)
			elseif number == 11 then head.model = wire.read_string(content, 0) end
		end
	end
	local has_it = false
	handlers[DISPLAY] = function(number, content)
		if number == 0 then finish((wire.read_string(content, 8)), true) end
	end
	local function bind(number, interface, version, id)
		--: is(number, Number)
		--: is(interface, String)
		--: is(version, Number)
		--: is(id, Number)
		--: returns()
		say(REGISTRY, 0, wire.u32(number) .. wire.string(interface) .. wire.u32(version) .. wire.u32(id))
	end
	local function hear_manager(number, content)
		--: is(number, Number)
		--: is(content, String)
		--: returns()
		if number == 0 then hear_head(wire.read_u32(content, 0))
		elseif number == 1 then
			local now = wire.read_u32(content, 0)
			serial = now
			hearing.arranged(connection, now)
		elseif number == 2 then finish("the desktop doesn't tell any more", false) end
	end
	-- The name of a screen, and whether it's asleep.
	local function hear_power(number)
		--: is(number, Number)
		--: returns()
		if power_manager == 0 then return end
		local power = { id = 0, number = number, name = "", is_on = nil } --: is(power, Power)
		local output = new(function(event, content) if event == NAME then power.name = wire.read_string(content, 0) end end)
		bind(number, OUTPUT, 4, output)
		power.id = new(function(event, content)
			if event == 0 then power.is_on = wire.read_u32(content, 0) ~= 0
			-- Somebody else decides about it, or it's gone.
			elseif event == 1 then power.is_on = nil end
			local now = serial
			if now then hearing.arranged(connection, now) end
		end)
		say(power_manager, GET_POWER, wire.u32(power.id) .. wire.u32(output))
		powers[#powers + 1] = power
	end
	-- What there is at first: the numbers of the outputs, and of the two managers.
	local outputs, manager_number, manager_version, power_number = {}, nil, 0, nil
	--: is(outputs, List(Number)); is(manager_number, Optional(Number)); is(power_number, Optional(Number))
	handlers[REGISTRY] = function(number, content)
		if number == 1 then
			local gone = wire.read_u32(content, 0)
			for i, one in ipairs(powers) do
				if one.number == gone then
					table.remove(powers, i)
					return
				end
			end
			return
		end
		local interface, at = wire.read_string(content, 4)
		local own = wire.read_u32(content, 0)
		if interface == INTERFACE then manager_number, manager_version = own, math.min(VERSION, wire.read_u32(content, at))
		elseif interface == POWER then power_number = own
		-- Before version 4 an output has no name.
		elseif interface == OUTPUT and wire.read_u32(content, at) >= 4 then
			if has_it then hear_power(own) else outputs[#outputs + 1] = own end
		end
	end

	local function got(data)
		--: is(data, String)
		--: returns()
		input = input .. data
		while #input >= 8 and not is_closed do
			local object, both = wire.read_u32(input, 0), wire.read_u32(input, 4)
			local size = math.floor(both / 65536)
			if size < 8 then return finish("the desktop sends nonsense", true) end
			if #input < size then return end
			local content = input:sub(9, size)
			input = input:sub(size + 1)
			local handler = handlers[object]
			if handler then
				local worked, ok = pcall(function()
					handler(both % 65536, content)
					return true
				end)
				if not worked then ok = nil end
				if not ok then return finish("the desktop sends nonsense", true) end
			end
		end
	end
	cancel = reach.open(function(stream, error_message)
		if not stream then return finish(error_message or "it can't be reached", false) end
		link = streams.link(stream, { on_data = got, on_ended = function(reason) finish(reason == "closed" and "the desktop has ended" or reason, false) end, on_bytes_sent = nil })
		say(DISPLAY, 1, wire.u32(REGISTRY))
		-- What there is has all come once this is answered.
		handlers[ALL_TOLD] = function()
			handlers[ALL_TOLD] = nil
			local own = manager_number
			if not own then return finish("the desktop doesn't let programs arrange its screens", true) end
			has_it = true
			-- First whether they are asleep: once the arrangement has been told, that is known, too.
			local power = power_number
			if power and wants_powers then
				power_manager = new(function() end)
				bind(power, POWER, 1, power_manager)
				for _, output in ipairs(outputs) do hear_power(output) end
			end
			manager = new(hear_manager)
			bind(own, INTERFACE, manager_version, manager)
		end
		say(DISPLAY, 0, wire.u32(ALL_TOLD))
	end)
	return connection
end

local function mode_of(mode)
	--: is(mode, Mode)
	--: returns(screens.DisplayMode)
	return { width_pixels = mode.width, height_pixels = mode.height, refresh_rate_hertz = mode.refresh_rate_millihertz / 1000 }
end

local function model_of(head)
	--: is(head, Head)
	--: returns(Optional(String))
	local both = (head.make .. " " .. head.model):gsub("^%s+", ""):gsub("%s+$", "")
	return both ~= "" and both or nil
end

return function(tools, reach)
	--: is(tools, results.EventLoop)
	--: is(reach, streams.Connector)
	--: returns(screens.ScreenManager)
	-- As of which arrangement each was told.
	local serials = weak_map() --: is(serials, Map(screens.Screen, Number))
	local function told_of(connection, serial)
		--: is(connection, Connection)
		--: is(serial, Number)
		--: returns(List(screens.Screen))
		local all = {} --: is(all, List(screens.Screen))
		for _, head in ipairs(connection.heads) do
			local modes, shown = {}, nil
			--: is(modes, List(screens.DisplayMode))
			--: is(shown, Optional(screens.ScreenConfiguration))
			for _, mode in ipairs(head.modes) do
				modes[#modes + 1] = mode_of(mode)
				if head.is_on and mode.id == head.mode_id then
					local turned, is_mirrored = turns.rotation_from_transform(head.turn)
					shown = { mode = mode_of(mode), x = head.x, y = head.y, scale = head.scale, clockwise_rotation = turned, is_mirrored = is_mirrored }
				end
			end
			local screen = { name = head.name, model = model_of(head), width_mm = head.width_mm > MM_UNKNOWN and head.width_mm or nil, height_mm = head.height_mm > MM_UNKNOWN and head.height_mm or nil, modes = modes, configuration = shown, is_asleep = nil }
			--: is(screen, screens.Screen)
			for _, power in ipairs(connection.powers) do if power.name == head.name and power.is_on ~= nil then screen.is_asleep = head.is_on and not power.is_on end end
			serials[screen] = serial
			all[#all + 1] = screen
		end
		return all
	end

	-- One connection for one thing. use(connection, serial): once all is known, and again whenever something changed, until it calls over(). commits: whether it is to change something from then on, which can't be stopped
	local function once(callback, use)
		--: is(callback, Function({ results.ErrorResult }, {}))
		--: is(use, Function({ Connection, Number, Function({}, {}), Function({}, {}) }, {}))
		--: returns(results.Operation)
		local is_over, is_committed = false, false
		local connection = nil
		--: is(connection, Optional(Connection))
		local late = function() end
		local function over()
			is_over = true
			tools.schedule(late, nil)
			local own = connection
			if own then own.close() end
		end
		local function lost(error_message)
			--: is(error_message, String)
			--: returns()
			if is_over then return end
			over()
			if is_committed then return callback({ discriminator = "unclear", error_message = error_message }) end
			callback({ discriminator = "not now", error_message = error_message, retry_after_ms = nil })
		end
		late = function() lost("the desktop doesn't answer") end
		tools.schedule(late, tools.now_ms() + PATIENCE_MS)
		connection = connect(tools, reach, true, { arranged = function(own, serial)
			if is_over then return end
			use(own, serial, over, function() is_committed = true end)
		end, ended = function(error_message, is_refused)
			if is_over then return end
			if not is_refused then return lost(error_message) end
			over()
			callback(results.failed(error_message))
		end })
		return { cancel = function()
			if is_over then return end
			over()
			if is_committed then return callback({ discriminator = "unclear", error_message = "it was stopped on the way" }) end
			callback({ discriminator = "stopped" })
		end }
	end

	local function configure(placements, is_change, callback)
		--: is(placements, List(screens.ScreenPlacement))
		--: is(is_change, Boolean)
		--: is(callback, results.ResultCallback(results.NoValue))
		--: returns(results.Operation)
		local is_asked = false
		return once(callback, function(connection, serial, over, commit)
			if is_asked then return end
			is_asked = true
			local by_name = {} --: is(by_name, Map(String, screens.ScreenPlacement))
			local function refuse(error_message)
				--: is(error_message, String)
				--: returns()
				over()
				callback(results.failed(error_message))
			end
			for _, one in ipairs(placements) do
				local own = serials[one.screen]
				if not own then return refuse(one.screen.name .. " isn't a screen of this desktop") end
				if by_name[one.screen.name] then return refuse(one.screen.name .. " is there twice") end
				if own ~= serial then
					over()
					return callback({ discriminator = "not now", error_message = "the screens have changed since they were listed", retry_after_ms = nil })
				end
				by_name[one.screen.name] = one
			end
			local own = connection.new(function(number)
				local said = HEARD_OF_CONFIGURATION[number]
				over()
				if said == "succeeded" then return callback(results.success_without_value) end
				if said == "cancelled" then return callback({ discriminator = "not now", error_message = "the screens have changed meanwhile", retry_after_ms = nil }) end
				callback(results.failed("the desktop can't show that"))
			end)
			connection.say(connection.manager(), SAY.create, wire.u32(own) .. wire.u32(serial))
			-- All have to be in it.
			for _, head in ipairs(connection.heads) do
				local placement = by_name[head.name]
				local shown = placement and placement.configuration
				if placement and not shown or not placement and not head.is_on then connection.say(own, SAY.disable, wire.u32(head.id))
				else
					local one = connection.new(function() end)
					connection.say(own, SAY.enable, wire.u32(one) .. wire.u32(head.id))
					if shown then
						local refresh, mode_id = math.floor(shown.mode.refresh_rate_hertz * 1000 + 0.5), nil
						--: is(mode_id, Optional(Number))
						for _, mode in ipairs(head.modes) do
							if mode.width == shown.mode.width_pixels and mode.height == shown.mode.height_pixels and mode.refresh_rate_millihertz == refresh then mode_id = mode.id end
						end
						if mode_id then connection.say(one, SAY.set_mode, wire.u32(mode_id))
						else connection.say(one, SAY.set_size, wire.u32(shown.mode.width_pixels) .. wire.u32(shown.mode.height_pixels) .. wire.u32(refresh)) end
						connection.say(one, SAY.set_position, wire.u32(shown.x) .. wire.u32(shown.y))
						connection.say(one, SAY.set_turn, wire.u32(turns.transform_from_configuration(shown)))
						connection.say(one, SAY.set_scale, wire.u32(math.floor(shown.scale * 256 + 0.5)))
					end
				end
			end
			if is_change then commit() end
			connection.say(own, is_change and SAY.apply or SAY.test, "")
		end)
	end

	return { list = function(callback)
		--: is(callback, results.ResultCallback(List(screens.Screen)))
		return once(callback, function(connection, serial, over)
			local all = told_of(connection, serial)
			over()
			callback(results.success(all))
		end)
	end, arrange = function(placements, callback)
		--: is(placements, List(screens.ScreenPlacement))
		--: is(callback, results.ResultCallback(results.NoValue))
		return configure(placements, true, callback)
	end, check_arrangement = function(placements, callback)
		--: is(placements, List(screens.ScreenPlacement))
		--: is(callback, results.ResultCallback(results.NoValue))
		return configure(placements, false, callback)
	end, set_asleep = function(is_asleep, callback)
		--: is(is_asleep, Boolean)
		--: is(callback, results.ResultCallback(results.NoValue))
		local is_said = false
		return once(callback, function(connection, _, over, commit)
			local shown = {} --: is(shown, Set(String))
			for _, head in ipairs(connection.heads) do if head.is_on then shown[head.name] = true end end
			local count, waiting = 0, false
			for _, power in ipairs(connection.powers) do
				if shown[power.name] then
					count = count + 1
					if power.is_on == nil then
						over()
						return callback(results.failed("another program decides whether " .. power.name .. " is asleep"))
					end
					if power.is_on == is_asleep then
						waiting = true
						if not is_said then connection.say(power.id, SET_POWER, wire.u32(is_asleep and 0 or 1)) end
					end
				end
			end
			is_said = true
			if waiting then return commit() end
			over()
			if count == 0 then return callback(results.failed("the desktop doesn't let programs decide whether screens are asleep")) end
			callback(results.success_without_value)
		end)
	end, subscribe_to_changes = function(follower)
		--: is(follower, results.EventListener(List(screens.Screen)))
		local steady, is_stopped, connection = results.create_order_enforcing_listener(follower), false, nil
		--: is(connection, Optional(Connection))
		local again = function() end
		again = function()
			if is_stopped then return end
			local is_first = true
			connection = connect(tools, reach, false, { arranged = function(own, serial)
				if is_first then steady.on_started({ can_have_missed_events = false }) end
				is_first = false
				steady.on_event(told_of(own, serial))
			end, ended = function(error_message)
				steady.on_interrupted(error_message)
				tools.schedule(again, tools.now_ms() + AGAIN_MS)
			end })
		end
		tools.schedule(again, tools.now_ms())
		return { cancel = function()
			is_stopped = true
			tools.schedule(again, nil)
			local own = connection
			if own then own.close() end
		end }
	end }
end
