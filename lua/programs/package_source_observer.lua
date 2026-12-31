-- From lua/programs/package_source.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local package_source = require("programs.package_source")
local results = require("results")
local call_observer = require("call_observer")
local change_plan = require("change_plans.change_plan")
local change_plan_observer = require("change_plans.change_plan_observer")

--: Installed_plan_removal = { does = "package_source.Installed.plan_removal", on = package_source.Installed, result = Optional(results.Result(change_plan.ChangePlan)) }
--: Installed_plan_update = { does = "package_source.Installed.plan_update", on = package_source.Installed, result = Optional(results.Result(change_plan.ChangePlan)) }
--: Available_plan_installation = { does = "package_source.Available.plan_installation", on = package_source.Available, result = Optional(results.Result(change_plan.ChangePlan)) }
--: ProgramSource_list_installed = { does = "package_source.ProgramSource.list_installed", on = package_source.ProgramSource, result = Optional(results.Result(List(package_source.Installed))) }
--: ProgramSource_search = { does = "package_source.ProgramSource.search", on = package_source.ProgramSource, given = String, part = Number, result = Optional(results.Result(call_observer.ObservedListPage(package_source.Available))) }
--: ProgramSource_plan_updates = { does = "package_source.ProgramSource.plan_updates", on = package_source.ProgramSource, result = Optional(results.Result(change_plan.ChangePlan)) }
--: ProgramSource_list_earlier = { does = "package_source.ProgramSource.list_earlier", on = package_source.ProgramSource, result = Optional(results.Result(List(change_plan.RestorableState))) }
--: Call = OneOf(Installed_plan_removal, Installed_plan_update, Available_plan_installation, ProgramSource_list_installed, ProgramSource_search, ProgramSource_plan_updates, ProgramSource_list_earlier, change_plan_observer.ChangePlan_apply_changes, change_plan_observer.ChangePlan_discard, change_plan_observer.RestorableState_plan_restore)
--: Watcher = { began = call_observer.CallStartedCallback(Call) }
--: Visitor = { Installed = Optional(Function({ package_source.Installed }, {})), Available = Optional(Function({ package_source.Available }, {})), ProgramSource = Optional(Function({ package_source.ProgramSource }, {})), ChangePlan = Optional(Function({ change_plan.ChangePlan }, {})), RestorableState = Optional(Function({ change_plan.RestorableState }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Installed_originals = weak_map() --: is(Installed_originals, Map(package_source.Installed, package_source.Installed))
local Available_originals = weak_map() --: is(Available_originals, Map(package_source.Available, package_source.Available))
local ProgramSource_originals = weak_map() --: is(ProgramSource_originals, Map(package_source.ProgramSource, package_source.ProgramSource))

local function change_plan_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(change_plan_observer.Watcher)
	return { began = watcher.began }
end
local function change_plan_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(change_plan_observer.Visitor)
	return { ChangePlan = visitor.ChangePlan, RestorableState = visitor.RestorableState }
end
local function walk_change_plan_ChangePlan(value, visitor)
	--: is(value, change_plan.ChangePlan)
	--: is(visitor, Visitor)
	--: returns()
	change_plan_observer.walks.ChangePlan(value, change_plan_visitor(visitor))
end
local function kind_change_plan_ChangePlan(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(change_plan.ChangePlan, change_plan.ChangePlan))
	return change_plan_observer.kinds.ChangePlan(change_plan_watcher(watcher))
end
local function walk_change_plan_RestorableState(value, visitor)
	--: is(value, change_plan.RestorableState)
	--: is(visitor, Visitor)
	--: returns()
	change_plan_observer.walks.RestorableState(value, change_plan_visitor(visitor))
end
local function kind_change_plan_RestorableState(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(change_plan.RestorableState, change_plan.RestorableState))
	return change_plan_observer.kinds.RestorableState(change_plan_watcher(watcher))
end

function kinds.Installed(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(package_source.Installed, package_source.Installed))
	local function unwrap(value)
		--: is(value, package_source.Installed)
		--: returns(package_source.Installed)
		return Installed_originals[value] or value
	end
	local function wrap(value)
		--: is(value, package_source.Installed)
		--: returns(package_source.Installed)
		local own_plan_removal = value.plan_removal
		local own_plan_update = value.plan_update
		local kept = {} --: is(kept, List(package_source.Installed))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			version = value.version,
			size_bytes = value.size_bytes,
			plan_removal = call_observer.wrap_async_function(own_plan_removal, kind_change_plan_ChangePlan(watcher), watcher.began, function(result)
				local call = { does = "package_source.Installed.plan_removal", on = on(), result = result } --: is(call, Installed_plan_removal)
				return call
			end),
			plan_update = own_plan_update and call_observer.wrap_async_function(own_plan_update, kind_change_plan_ChangePlan(watcher), watcher.began, function(result)
				local call = { does = "package_source.Installed.plan_update", on = on(), result = result } --: is(call, Installed_plan_update)
				return call
			end) or nil,
		} --: is(wrapped, package_source.Installed)
		kept[1] = wrapped
		Installed_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Installed(value)
	--: is(value, package_source.Installed)
	--: returns(String)
	return call_observer.format_record("Installed", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("version", call_observer.create_optional_formatter(call_observer.quote_text)(value.version)) .. call_observer.format_field("size_bytes", call_observer.create_optional_formatter(call_observer.text_from_number)(value.size_bytes)))
end
function walks.Installed(value, visitor)
	--: is(value, package_source.Installed)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Installed
	if take then take(value) end
end

function kinds.Available(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(package_source.Available, package_source.Available))
	local function unwrap(value)
		--: is(value, package_source.Available)
		--: returns(package_source.Available)
		return Available_originals[value] or value
	end
	local function wrap(value)
		--: is(value, package_source.Available)
		--: returns(package_source.Available)
		local own_plan_installation = value.plan_installation
		local kept = {} --: is(kept, List(package_source.Available))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			version = value.version,
			about = value.about,
			is_installed = value.is_installed,
			plan_installation = call_observer.wrap_async_function(own_plan_installation, kind_change_plan_ChangePlan(watcher), watcher.began, function(result)
				local call = { does = "package_source.Available.plan_installation", on = on(), result = result } --: is(call, Available_plan_installation)
				return call
			end),
		} --: is(wrapped, package_source.Available)
		kept[1] = wrapped
		Available_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Available(value)
	--: is(value, package_source.Available)
	--: returns(String)
	return call_observer.format_record("Available", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("version", call_observer.create_optional_formatter(call_observer.quote_text)(value.version)) .. call_observer.format_field("about", call_observer.create_optional_formatter(call_observer.quote_text)(value.about)) .. call_observer.format_field("is_installed", call_observer.create_optional_formatter(call_observer.text_from_boolean)(value.is_installed)))
end
function walks.Available(value, visitor)
	--: is(value, package_source.Available)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Available
	if take then take(value) end
end

function kinds.ProgramSource(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(package_source.ProgramSource, package_source.ProgramSource))
	local function unwrap(value)
		--: is(value, package_source.ProgramSource)
		--: returns(package_source.ProgramSource)
		return ProgramSource_originals[value] or value
	end
	local function wrap(value)
		--: is(value, package_source.ProgramSource)
		--: returns(package_source.ProgramSource)
		local own_list_installed = value.list_installed
		local own_search = value.search
		local own_plan_updates = value.plan_updates
		local own_list_earlier = value.list_earlier
		local kept = {} --: is(kept, List(package_source.ProgramSource))
		local function on() return kept[1] or value end
		local wrapped = {
			list_installed = call_observer.wrap_async_function(own_list_installed, call_observer.create_list_wrapper(kinds.Installed(watcher)), watcher.began, function(result)
				local call = { does = "package_source.ProgramSource.list_installed", on = on(), result = result } --: is(call, ProgramSource_list_installed)
				return call
			end),
			search = function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_list_function(function(own_told) return own_search(call_observer.text_wrapper.unwrap(given), own_told) end, kinds.Available(watcher), watcher.began, function(part, result)
				local call = { does = "package_source.ProgramSource.search", on = on(), given = given_noted, part = part, result = result } --: is(call, ProgramSource_search)
				return call
			end, 1)(told)
		end,
			plan_updates = call_observer.wrap_async_function(own_plan_updates, kind_change_plan_ChangePlan(watcher), watcher.began, function(result)
				local call = { does = "package_source.ProgramSource.plan_updates", on = on(), result = result } --: is(call, ProgramSource_plan_updates)
				return call
			end),
			list_earlier = own_list_earlier and call_observer.wrap_async_function(own_list_earlier, call_observer.create_list_wrapper(kind_change_plan_RestorableState(watcher)), watcher.began, function(result)
				local call = { does = "package_source.ProgramSource.list_earlier", on = on(), result = result } --: is(call, ProgramSource_list_earlier)
				return call
			end) or nil,
		} --: is(wrapped, package_source.ProgramSource)
		kept[1] = wrapped
		ProgramSource_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.ProgramSource(_)
	--: is(_, package_source.ProgramSource)
	--: returns(String)
	return "ProgramSource"
end
function walks.ProgramSource(value, visitor)
	--: is(value, package_source.ProgramSource)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.ProgramSource
	if take then take(value) end
end

function M.Installed(value, watcher)
	--: is(value, package_source.Installed)
	--: is(watcher, Watcher)
	--: returns(package_source.Installed)
	return kinds.Installed(watcher).wrap(value)
end

function M.Available(value, watcher)
	--: is(value, package_source.Available)
	--: is(watcher, Watcher)
	--: returns(package_source.Available)
	return kinds.Available(watcher).wrap(value)
end

function M.ProgramSource(value, watcher)
	--: is(value, package_source.ProgramSource)
	--: is(watcher, Watcher)
	--: returns(package_source.ProgramSource)
	return kinds.ProgramSource(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "change_plan.ChangePlan.apply_changes" then
		change_plan_observer.visit(call, change_plan_visitor(visitor))
	elseif call.does == "change_plan.ChangePlan.discard" then
		change_plan_observer.visit(call, change_plan_visitor(visitor))
	elseif call.does == "change_plan.RestorableState.plan_restore" then
		change_plan_observer.visit(call, change_plan_visitor(visitor))
	elseif call.does == "package_source.Installed.plan_removal" then
		walks.Installed(call.on, visitor)
		call_observer.walk_result(walk_change_plan_ChangePlan)(call.result, visitor)
	elseif call.does == "package_source.Installed.plan_update" then
		walks.Installed(call.on, visitor)
		call_observer.walk_result(walk_change_plan_ChangePlan)(call.result, visitor)
	elseif call.does == "package_source.Available.plan_installation" then
		walks.Available(call.on, visitor)
		call_observer.walk_result(walk_change_plan_ChangePlan)(call.result, visitor)
	elseif call.does == "package_source.ProgramSource.list_installed" then
		walks.ProgramSource(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.Installed))(call.result, visitor)
	elseif call.does == "package_source.ProgramSource.search" then
		walks.ProgramSource(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list_page(walks.Available))(call.result, visitor)
	elseif call.does == "package_source.ProgramSource.plan_updates" then
		walks.ProgramSource(call.on, visitor)
		call_observer.walk_result(walk_change_plan_ChangePlan)(call.result, visitor)
	else
		walks.ProgramSource(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walk_change_plan_RestorableState))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "change_plan.ChangePlan.apply_changes" then
		return change_plan_observer.to_text(call)
	elseif call.does == "change_plan.ChangePlan.discard" then
		return change_plan_observer.to_text(call)
	elseif call.does == "change_plan.RestorableState.plan_restore" then
		return change_plan_observer.to_text(call)
	elseif call.does == "package_source.Installed.plan_removal" then
		return texts.Installed(call.on) .. ": plan_removal()" .. call_observer.create_result_formatter(change_plan_observer.texts.ChangePlan)(call.result)
	elseif call.does == "package_source.Installed.plan_update" then
		return texts.Installed(call.on) .. ": plan_update()" .. call_observer.create_result_formatter(change_plan_observer.texts.ChangePlan)(call.result)
	elseif call.does == "package_source.Available.plan_installation" then
		return texts.Available(call.on) .. ": plan_installation()" .. call_observer.create_result_formatter(change_plan_observer.texts.ChangePlan)(call.result)
	elseif call.does == "package_source.ProgramSource.list_installed" then
		return texts.ProgramSource(call.on) .. ": list_installed()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Installed))(call.result)
	elseif call.does == "package_source.ProgramSource.search" then
		return texts.ProgramSource(call.on) .. ": search(" .. call_observer.quote_text(call.given) .. ", part " .. call.part .. ")" .. call_observer.create_result_formatter(call_observer.create_list_page_formatter(texts.Available))(call.result)
	elseif call.does == "package_source.ProgramSource.plan_updates" then
		return texts.ProgramSource(call.on) .. ": plan_updates()" .. call_observer.create_result_formatter(change_plan_observer.texts.ChangePlan)(call.result)
	else
		return texts.ProgramSource(call.on) .. ": list_earlier()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(change_plan_observer.texts.RestorableState))(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
