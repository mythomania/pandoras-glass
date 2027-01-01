-- network_manager_networks(tools, bus) -> the networks.network.Networks of NetworkManager: Wi-Fi, cables, VPNs and what else it has a profile for. bus: the system's
--
-- NetworkManager keeps profiles, and shows access points. A Network is all access points that have the same name and protection, with the profiles for it; or a profile
-- of something else. A profile that was made for joining goes again if that fails, so nothing is kept that never worked. What is asked never contains a password: only
-- GetSecrets would tell those, and it isn't called.
-- A VPN whose plugin has to ask something isn't built: it fails with what NetworkManager says then. A Wi-Fi that wants an account is only joined with
-- a profile that somebody made: it has the certificate by which NetworkManager knows whose network it is. Without that, anybody could call theirs the same and be sent the password.
local active_made = require("dbus.made.org_freedesktop_NetworkManager_Connection_Active")
local bus_objects = require("services.bus_objects")
local results_from_bus_calls = require("services.results_from_bus_calls")
local connection_made = require("dbus.made.org_freedesktop_NetworkManager_Settings_Connection")
local device_made = require("dbus.made.org_freedesktop_NetworkManager_Device")
local state_subscriptions = require("services.state_subscriptions")
local manager_made = require("dbus.made.org_freedesktop_NetworkManager")
local networks = require("networks.network")
local point_made = require("dbus.made.org_freedesktop_NetworkManager_AccessPoint")
local problems = require("dbus.call_errors")
local results = require("results")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wireless_made = require("dbus.made.org_freedesktop_NetworkManager_Device_Wireless")

--: local Nothing = results.NoValue
--: Settings = Map(String, Map(String, values.Variant))
--: Profile = { path = String, name = String, connection_type = String, ssid = Optional(String), settings = Settings }
--: Active = { path = String, state = Number }
--: Said = { state = Number, reason = Number }
-- key: how a password goes into a profile: "psk", "sae", "account", or nil for none.
--: Found = { name = String, protection = networks.Protection, key = Optional(String), strength = Number, point = String, device = String, profiles = List(Profile) }
--: Way = { profile = Optional(Profile), device = String, point = String, name = String, key = Optional(String) }

local OPTIONS = bus_objects.CALL_OPTIONS
local MANAGER = "/org/freedesktop/NetworkManager"
-- NMDeviceType, NMDeviceState, NMActiveConnectionState, NMActiveConnectionStateReason, NMDeviceStateReason, NM80211ApFlags, NM80211ApSecurityFlags: libnm-core-public/nm-dbus-interface.h
local ETHERNET, WIFI = 1, 2
local UNAVAILABLE = 20
local ACTIVATED, DEACTIVATED = 2, 4
local DEVICE_GONE, NO_SECRETS, LOGIN_FAILED = 3, 9, 10
local PRIVACY, KEY_PSK, KEY_ACCOUNT, KEY_SAE, KEY_OPEN_ENCRYPTED = 1, 0x100, 0x200, 0x400, 0x800
local WIFI_TYPE, SECURITY, ACCOUNT = "802-11-wireless", "802-11-wireless-security", "802-1x"
local KINDS = { [WIFI_TYPE] = "Wi-Fi", ["802-3-ethernet"] = "cable", vpn = "VPN", wireguard = "VPN", gsm = "mobile", cdma = "mobile" }
--: is(KINDS, Map(String, networks.NetworkKind))
-- Such as the bridges of containers: NetworkManager shows them, but others look after them.
local OTHERS = { loopback = true, bridge = true, tun = true, veth = true, dummy = true }
--: is(OTHERS, Set(String))
-- It gives up by itself well before.
local JOIN_MS = 120000
-- How long the device can take to say why, after the connection is over.
local WHY_MS = 1000
local VETH = 20
local DEVICE_FAILED = 120
local WHY = { [4] = "it can't be set up", [5] = "no address was given", [7] = "a password is missing or wrong", [8] = "the connection broke off", [10] = "the login didn't work", [11] = "it took too long", [53] = "it isn't in reach any more" }
--: is(WHY, Map(Number, String))
local DEVICE_NO_SECRETS = 7

local function has(flags, bit)
	--: is(flags, Number)
	--: is(bit, Number)
	--: returns(Boolean)
	return math.floor(flags / bit) % 2 == 1
end
local function text(value)
	--: is(value, String)
	--: returns(values.Variant)
	return values.variant("s", values.text(value))
end

local function protection_of(point)
	--: is(point, bus_objects.InterfaceProperties)
	--: returns(networks.Protection, Optional(String))
	local keys, either = bus_objects.get_number(point, "RsnFlags") or 0, bus_objects.get_number(point, "WpaFlags") or 0
	if has(keys, KEY_ACCOUNT) or has(either, KEY_ACCOUNT) then return "account", "account" end
	if has(keys, KEY_PSK) or has(either, KEY_PSK) then return "password", "psk" end
	if has(keys, KEY_SAE) then return "password", "sae" end
	if has(keys, KEY_OPEN_ENCRYPTED) then return "nothing", "owe" end
	if has(bus_objects.get_number(point, "Flags") or 0, PRIVACY) then return "unsafe", "wep" end
	return "nothing", nil
end

-- The part of a profile that has the password.
local function secured(settings, key, login)
	--: is(settings, Settings)
	--: is(key, String)
	--: is(login, results.Credentials)
	--: returns()
	local own = {} --: is(own, Map(String, values.Variant))
	for name, value in pairs(settings[SECURITY] or {}) do own[name] = value end
	if key == "account" then
		own["key-mgmt"] = text("wpa-eap")
		-- What the profile checks of the other side stays.
		local account = {} --: is(account, Map(String, values.Variant))
		for name, value in pairs(settings[ACCOUNT] or {}) do account[name] = value end
		account.identity, account.password = text(login.user_name), text(login.password)
		settings[ACCOUNT] = account
	else
		own["key-mgmt"] = own["key-mgmt"] or text(key == "sae" and "sae" or "wpa-psk")
		own.psk = text(login.password)
	end
	settings[SECURITY] = own
end

return function(tools, bus)
	--: is(tools, results.EventLoop)
	--: is(bus, services.Bus)
	local service = bus.service("org.freedesktop.NetworkManager")
	-- Where its ObjectManager is.
	local root, manager = service.object("/org/freedesktop"), service.object(MANAGER)

	-- login: nil for what is kept, or for none.
	local function join(way, login, told)
		--: is(way, Way)
		--: is(login, Optional(results.Credentials))
		--: is(told, results.ResultCallback(networks.Joined))
		--: returns(results.Operation)
		local steps, is_over, path, made = results.create_operation_sequence(), false, nil, nil
		--: is(path, Optional(String)); is(made, Optional(String))
		-- What was said of each before anybody knew which one is ours.
		local said = {} --: is(said, Map(String, Said))
		-- Why the device failed. The connection itself only says that the device is gone.
		local device_reason = nil --: is(device_reason, Optional(Number))
		local is_waiting, is_late = false, false
		local late = function() end
		local stop_hearing, stop_hearing_device = function() end, function() end
		local expire = function() end
		local function finish(result)
			--: is(result, results.Result(networks.Joined))
			--: returns()
			if is_over then return end
			is_over = true
			stop_hearing()
			stop_hearing_device()
			tools.schedule(expire, nil)
			tools.schedule(late, nil)
			local new, own = made, path
			local is_joined = false
			if result.discriminator == "done" then is_joined = result.value.discriminator == "joined" else is_joined = false end
			if not is_joined then
				-- Whatever becomes of these: what was to happen didn't.
				if new then connection_made.call.Delete(service.object(new), OPTIONS, function() end)
				elseif own then manager_made.call.DeactivateConnection(manager, own, OPTIONS, function() end) end
			end
			told(result)
		end
		local function need(is_first)
			--: is(is_first, Boolean)
			--: returns()
			local needs = { discriminator = "needs password", is_first = is_first, go_on = function(own, tell) return join(way, own, tell) end }
			--: is(needs, networks.NeedsPassword)
			finish(results.success(needs))
		end
		local function check()
			local own = path
			local now = own and said[own]
			if not now then return end
			if now.state == ACTIVATED then
				local joined = { discriminator = "joined" } --: is(joined, networks.InIt)
				return finish(results.success(joined))
			end
			if now.state ~= DEACTIVATED then return end
			local why = device_reason
			if now.reason == DEVICE_GONE and way.device ~= "/" and not why and not is_late then
				if not is_waiting then
					is_waiting = true
					tools.schedule(late, tools.now_ms() + WHY_MS)
				end
				return
			end
			if way.key and (now.reason == NO_SECRETS or now.reason == LOGIN_FAILED or why == DEVICE_NO_SECRETS) then return need(login == nil) end
			finish(results.failed(("NetworkManager couldn't join %s: %s"):format(way.name, why and WHY[why] or ("reason %d"):format(why or now.reason))))
		end
		late = function()
			is_late = true
			check()
		end
		expire = function() finish({ discriminator = "unclear", error_message = "it takes too long" }) end
		tools.schedule(expire, tools.now_ms() + JOIN_MS)
		stop_hearing = manager.subscribe_to_subtree_signals(active_made.NAME, "StateChanged", function(got)
			local from = got and got.message.path
			if not got or not from or got.message.signature ~= "uu" then return end
			said[from] = { state = got.body:u(), reason = got.body:u() }
			check()
		end)
		stop_hearing_device = manager.subscribe_to_subtree_signals(device_made.NAME, "StateChanged", function(got)
			-- Only since ours began: the device can still be ending something else.
			if not got or not path or got.message.path ~= way.device or got.message.signature ~= "uuu" then return end
			local state, _, reason = got.body:u(), got.body:u(), got.body:u()
			if state ~= DEVICE_FAILED then return end
			device_reason = reason
			check()
		end)
		local function begun(own)
			--: is(own, String)
			--: returns()
			path = own
			check()
			if is_over then return end
			-- It can be joined already; then nothing more is said.
			results_from_bus_calls.run_call(steps, false, function(done) return active_made.read.State(service.object(own), OPTIONS, done) end, function() end, function(state)
				if state == ACTIVATED then
					said[own] = { state = state, reason = 0 }
					check()
				end
			end)
		end
		local profile = way.profile
		if not profile then
			local settings = { connection = { type = text(WIFI_TYPE), id = text(way.name) }, [WIFI_TYPE] = { ssid = values.variant("ay", values.bytes(way.name)) } }
			--: is(settings, Settings)
			if way.key == "owe" then settings[SECURITY] = { ["key-mgmt"] = text("owe") } elseif login and way.key then secured(settings, way.key, login) end
			local none = {} --: is(none, Map(String, values.Variant))
			results_from_bus_calls.run_call(steps, true, function(done) return manager_made.call.AddAndActivateConnection2(manager, settings, way.device, way.point, none, OPTIONS, done) end, finish, function(answer)
				made = answer.path
				begun(answer.active_connection)
			end)
		else
			local function activate()
				results_from_bus_calls.run_call(steps, true, function(done) return manager_made.call.ActivateConnection(manager, profile.path, way.device, way.point, OPTIONS, done) end, finish, function(answer) begun(answer.active_connection) end)
			end
			if login and way.key then
				secured(profile.settings, way.key, login)
				results_from_bus_calls.run_call(steps, true, function(done) return connection_made.call.Update(service.object(profile.path), profile.settings, OPTIONS, done) end, finish, activate)
			else activate() end
		end
		return { cancel = function()
			if is_over then return end
			steps.operation.cancel()
			finish({ discriminator = "unclear", error_message = "it was stopped on the way" })
		end }
	end

	local function leave(active)
		--: is(active, Optional(Active))
		--: returns(Optional(Function({ results.ResultCallback(Nothing) }, { results.Operation })))
		if not active then return nil end
		return function(told) return results_from_bus_calls.start_operation_without_value(function(done) return manager_made.call.DeactivateConnection(manager, active.path, OPTIONS, done) end, told) end
	end
	-- Several profiles can be for the same network.
	local function forget(profiles)
		--: is(profiles, List(Profile))
		--: returns(Optional(Function({ results.ResultCallback(Nothing) }, { results.Operation })))
		if #profiles == 0 then return nil end
		return function(told)
			local steps, at = results.create_operation_sequence(), 0
			local function next_one()
				--: returns()
				at = at + 1
				local one = profiles[at]
				if not one then return told(results.success_without_value) end
				results_from_bus_calls.run_call(steps, true, function(done) return connection_made.call.Delete(service.object(one.path), OPTIONS, done) end, told, function() next_one() end)
			end
			next_one()
			return steps.operation
		end
	end

	local function read_profiles(steps, objects, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(objects, bus_objects.ManagedObjects)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(Profile) }, {}))
		--: returns()
		local left, all = bus_objects.list_objects_with_interface(objects, connection_made.NAME), {}
		--: is(all, List(Profile))
		local function next_one()
			--: returns()
			local one = table.remove(left, 1)
			if not one then return next_(all) end
			results_from_bus_calls.run_call(steps, false, function(done) return connection_made.call.GetSettings(service.object(one.path), OPTIONS, done) end, function(trouble)
				-- It can have gone meanwhile.
				if trouble.discriminator == "stopped" or trouble.discriminator == "not now" then return fail(trouble) end
				next_one()
			end, function(answer)
				local own = answer.settings
				all[#all + 1] = { path = one.path, name = bus_objects.get_text(own.connection, "id") or "", connection_type = bus_objects.get_text(own.connection, "type") or "", ssid = bus_objects.get_text(own[WIFI_TYPE], "ssid"), settings = own }
				next_one()
			end)
		end
		next_one()
	end

	local function list(told)
		--: is(told, results.ResultCallback(List(networks.Network)))
		--: returns(results.Operation)
		local steps = results.create_operation_sequence()
		bus_objects.get_managed_objects(steps, root, told, function(objects)
			read_profiles(steps, objects, told, function(profiles)
				local all, active, ready, used = {}, {}, false, {}
				--: is(all, List(networks.Network)); is(active, Map(String, Active)); is(used, Set(String))
				for _, one in ipairs(bus_objects.list_objects_with_interface(objects, active_made.NAME)) do
					local profile, state = bus_objects.get_text(one.interface_properties, "Connection"), bus_objects.get_number(one.interface_properties, "State") or 0
					if profile and state <= ACTIVATED then active[profile] = { path = one.path, state = state } end
				end
				local plugs = {} --: is(plugs, Set(String))
				for _, one in ipairs(bus_objects.list_objects_with_interface(objects, device_made.NAME)) do
					local type_ = bus_objects.get_number(one.interface_properties, "DeviceType")
					if (type_ == ETHERNET or type_ == VETH) and (bus_objects.get_number(one.interface_properties, "State") or 0) > UNAVAILABLE then
						ready = true
						plugs[bus_objects.get_text(one.interface_properties, "Interface") or ""] = true
					end
				end
				local found, by_key = {}, {}
				--: is(found, List(Found)); is(by_key, Map(String, Found))
				for _, device in ipairs(bus_objects.list_objects_with_interface(objects, wireless_made.NAME)) do
					for _, path in ipairs(bus_objects.get_text_list(device.interface_properties, "AccessPoints")) do
						local point = (objects[path] or {})[point_made.NAME]
						local name = bus_objects.get_text(point, "Ssid")
						if point and name then
							local protection, key = protection_of(point)
							local strength, id = (bus_objects.get_number(point, "Strength") or 0) / 100, name .. "\0" .. (key or "")
							local known = by_key[id]
							local own = known
							if not own then
								local new = { name = name, protection = protection, key = key, strength = -1, point = path, device = device.path, profiles = {} } --: is(new, Found)
								own = new
							end
							if strength > own.strength then own.strength, own.point, own.device = strength, path, device.path end
							if not known then by_key[id], found[#found + 1] = own, own end
						end
					end
				end
				for _, one in ipairs(found) do
					local joined, ours = nil, {}
					--: is(joined, Optional(Active)); is(ours, List(Profile))
					for _, profile in ipairs(profiles) do
						-- One with a password isn't for one without, though the names are the same.
						if profile.ssid == one.name and (profile.settings[SECURITY] ~= nil) == (one.key ~= nil) then
							ours[#ours + 1], used[profile.path] = profile, true
							joined = joined or active[profile.path]
						end
					end
					local way = { profile = ours[1], device = one.device, point = one.point, name = one.name, key = one.key ~= "owe" and one.key or nil } --: is(way, Way)
					if one.key == "owe" then way.key = "owe" end
					all[#all + 1] = { name = one.name, of_kind = "Wi-Fi", is_joined = joined ~= nil and joined.state == ACTIVATED, is_known = #ours > 0, is_in_reach = true, strength = one.strength, protection = one.protection,
						join = function(tell)
							if way.key == "wep" then return results.deliver_later(tools, tell, results.failed("NetworkManager can't join this kind any more")) end
							if not way.profile and one.protection == "account" then
								return results.deliver_later(tools, tell, results.failed("this network wants an account, and there is no profile with the certificate that says whose network it is"))
							end
							if not way.profile and one.protection == "password" then
								local needs = { discriminator = "needs password", is_first = true, go_on = function(own, told_again) return join(way, own, told_again) end }
								--: is(needs, networks.NeedsPassword)
								return results.deliver_later(tools, tell, results.success(needs))
							end
							return join(way, nil, tell)
						end, leave = leave(joined), forget = forget(ours) }
				end
				for _, profile in ipairs(profiles) do
					if not used[profile.path] and not OTHERS[profile.connection_type] then
						local kind, joined, plug = KINDS[profile.connection_type] or "other", active[profile.path], bus_objects.get_text(profile.settings.connection, "interface-name")
						local is_in_reach = joined ~= nil or kind == "VPN" or kind == "cable" and (plug and plugs[plug] or not plug and ready)
						local way = { profile = profile, device = "/", point = "/", name = profile.name, key = nil } --: is(way, Way)
						all[#all + 1] = { name = profile.ssid or profile.name, of_kind = kind, is_joined = joined ~= nil and joined.state == ACTIVATED, is_known = true, is_in_reach = is_in_reach == true, strength = nil,
							protection = profile.ssid and (profile.settings[SECURITY] and "password" or "nothing") or "unknown", join = function(tell)
								if kind == "Wi-Fi" then return results.deliver_later(tools, tell, { discriminator = "not now", error_message = "it isn't in reach", retry_after_ms = nil }) end
								return join(way, nil, tell)
							end, leave = leave(joined), forget = forget({ profile }) }
					end
				end
				networks.order(all)
				told(results.success(all))
			end)
		end)
		return steps.operation
	end

	local function look_around(told)
		--: is(told, results.ResultCallback(Nothing))
		--: returns(results.Operation)
		local steps = results.create_operation_sequence()
		bus_objects.get_managed_objects(steps, root, told, function(objects)
			local left = bus_objects.list_objects_with_interface(objects, wireless_made.NAME)
			if #left == 0 then return told(results.failed("there is no Wi-Fi here")) end
			local function next_one()
				--: returns()
				local one = table.remove(left, 1)
				if not one then return told(results.success_without_value) end
				local device, before, none = service.object(one.path), bus_objects.get_number(one.interface_properties, "LastScan") or -1, {}
				--: is(none, Map(String, values.Variant))
				results_from_bus_calls.run_call(steps, false, function(done) return wireless_made.call.RequestScan(device, none, OPTIONS, done) end, told, function()
					results_from_bus_calls.run_call(steps, false, function(done)
						local own, is_told = { stop = function() end }, false
						local function tell(now, problem)
							--: is(now, Optional(wireless_made.Properties))
							--: is(problem, Optional(problems.Problem))
							--: returns()
							if is_told then return end
							is_told = true
							own.stop()
							done(now, problem)
						end
						local following = wireless_made.follow(device, OPTIONS, function(now, problem)
							if now and (tonumber(now.LastScan) or -1) <= before then return end
							tell(now, problem)
						end)
						-- A radio that is off never says so.
						local late = function() tell(nil, problems.new("late", "the search doesn't end")) end
						tools.schedule(late, tools.now_ms() + results_from_bus_calls.CALL_TIMEOUT_MS)
						own.stop = function()
							following.stop()
							tools.schedule(late, nil)
						end
						return own.stop
					end, told, function() next_one() end)
				end)
			end
			next_one()
		end)
		return steps.operation
	end

	return { list = list, look_around = look_around, radio = { find_whether_on = function(told)
		return results_from_bus_calls.start_operation(false, function(done) return manager_made.read.WirelessEnabled(manager, OPTIONS, done) end, told)
	end, change = function(whether, told)
		return results_from_bus_calls.start_operation_without_value(function(done) return manager_made.write.WirelessEnabled(manager, whether, OPTIONS, done) end, told)
	end }, follow = function(follower) return state_subscriptions.subscribe_to_state(tools, list, bus_objects.create_change_subscriber(root), networks.serialize_visible_state, follower) end }
end
