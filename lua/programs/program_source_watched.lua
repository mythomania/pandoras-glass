-- From lua/programs/program_source.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local program_source = require("programs.program_source")
local results = require("results")
local watching = require("watching")
local plan = require("plans.plan")
local plan_watched = require("plans.plan_watched")

--: Installed_plan_removal = { does = "program_source.Installed.plan_removal", on = program_source.Installed, result = Optional(results.Result(plan.Plan)) }
--: Installed_plan_update = { does = "program_source.Installed.plan_update", on = program_source.Installed, result = Optional(results.Result(plan.Plan)) }
--: Available_plan_installation = { does = "program_source.Available.plan_installation", on = program_source.Available, result = Optional(results.Result(plan.Plan)) }
--: ProgramSource_list_installed = { does = "program_source.ProgramSource.list_installed", on = program_source.ProgramSource, result = Optional(results.Result(List(program_source.Installed))) }
--: ProgramSource_search = { does = "program_source.ProgramSource.search", on = program_source.ProgramSource, given = String, part = Number, result = Optional(results.Result(watching.ObservedListPage(program_source.Available))) }
--: ProgramSource_plan_updates = { does = "program_source.ProgramSource.plan_updates", on = program_source.ProgramSource, result = Optional(results.Result(plan.Plan)) }
--: ProgramSource_list_earlier = { does = "program_source.ProgramSource.list_earlier", on = program_source.ProgramSource, result = Optional(results.Result(List(plan.Snapshot))) }
--: Call = OneOf(Installed_plan_removal, Installed_plan_update, Available_plan_installation, ProgramSource_list_installed, ProgramSource_search, ProgramSource_plan_updates, ProgramSource_list_earlier, plan_watched.Plan_carry_out, plan_watched.Plan_discard, plan_watched.Snapshot_plan_return)
--: Watcher = { began = watching.CallStartedCallback(Call) }
--: Visitor = { Installed = Optional(Function({ program_source.Installed }, {})), Available = Optional(Function({ program_source.Available }, {})), ProgramSource = Optional(Function({ program_source.ProgramSource }, {})), Plan = Optional(Function({ plan.Plan }, {})), Snapshot = Optional(Function({ plan.Snapshot }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Installed_originals = weak_map() --: is(Installed_originals, Map(program_source.Installed, program_source.Installed))
local Available_originals = weak_map() --: is(Available_originals, Map(program_source.Available, program_source.Available))
local ProgramSource_originals = weak_map() --: is(ProgramSource_originals, Map(program_source.ProgramSource, program_source.ProgramSource))

local function plan_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(plan_watched.Watcher)
	return { began = watcher.began }
end
local function plan_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(plan_watched.Visitor)
	return { Plan = visitor.Plan, Snapshot = visitor.Snapshot }
end
local function walk_plan_Plan(value, visitor)
	--: is(value, plan.Plan)
	--: is(visitor, Visitor)
	--: returns()
	plan_watched.walks.Plan(value, plan_visitor(visitor))
end
local function kind_plan_Plan(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(plan.Plan, plan.Plan))
	return plan_watched.kinds.Plan(plan_watcher(watcher))
end
local function walk_plan_Snapshot(value, visitor)
	--: is(value, plan.Snapshot)
	--: is(visitor, Visitor)
	--: returns()
	plan_watched.walks.Snapshot(value, plan_visitor(visitor))
end
local function kind_plan_Snapshot(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(plan.Snapshot, plan.Snapshot))
	return plan_watched.kinds.Snapshot(plan_watcher(watcher))
end

function kinds.Installed(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(program_source.Installed, program_source.Installed))
	local function unwrap(value)
		--: is(value, program_source.Installed)
		--: returns(program_source.Installed)
		return Installed_originals[value] or value
	end
	local function wrap(value)
		--: is(value, program_source.Installed)
		--: returns(program_source.Installed)
		local own_plan_removal = value.plan_removal
		local own_plan_update = value.plan_update
		local kept = {} --: is(kept, List(program_source.Installed))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			version = value.version,
			size_bytes = value.size_bytes,
			plan_removal = watching.wrap_async_function(own_plan_removal, kind_plan_Plan(watcher), watcher.began, function(result)
				local call = { does = "program_source.Installed.plan_removal", on = on(), result = result } --: is(call, Installed_plan_removal)
				return call
			end),
			plan_update = own_plan_update and watching.wrap_async_function(own_plan_update, kind_plan_Plan(watcher), watcher.began, function(result)
				local call = { does = "program_source.Installed.plan_update", on = on(), result = result } --: is(call, Installed_plan_update)
				return call
			end) or nil,
		} --: is(wrapped, program_source.Installed)
		kept[1] = wrapped
		Installed_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Installed(value)
	--: is(value, program_source.Installed)
	--: returns(String)
	return watching.fields("Installed", watching.field("name", watching.quoted(value.name)) .. watching.field("version", watching.optional_text(watching.quoted)(value.version)) .. watching.field("size_bytes", watching.optional_text(watching.number_text)(value.size_bytes)))
end
function walks.Installed(value, visitor)
	--: is(value, program_source.Installed)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Installed
	if take then take(value) end
end

function kinds.Available(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(program_source.Available, program_source.Available))
	local function unwrap(value)
		--: is(value, program_source.Available)
		--: returns(program_source.Available)
		return Available_originals[value] or value
	end
	local function wrap(value)
		--: is(value, program_source.Available)
		--: returns(program_source.Available)
		local own_plan_installation = value.plan_installation
		local kept = {} --: is(kept, List(program_source.Available))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			version = value.version,
			about = value.about,
			is_installed = value.is_installed,
			plan_installation = watching.wrap_async_function(own_plan_installation, kind_plan_Plan(watcher), watcher.began, function(result)
				local call = { does = "program_source.Available.plan_installation", on = on(), result = result } --: is(call, Available_plan_installation)
				return call
			end),
		} --: is(wrapped, program_source.Available)
		kept[1] = wrapped
		Available_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Available(value)
	--: is(value, program_source.Available)
	--: returns(String)
	return watching.fields("Available", watching.field("name", watching.quoted(value.name)) .. watching.field("version", watching.optional_text(watching.quoted)(value.version)) .. watching.field("about", watching.optional_text(watching.quoted)(value.about)) .. watching.field("is_installed", watching.optional_text(watching.boolean_text)(value.is_installed)))
end
function walks.Available(value, visitor)
	--: is(value, program_source.Available)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Available
	if take then take(value) end
end

function kinds.ProgramSource(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(program_source.ProgramSource, program_source.ProgramSource))
	local function unwrap(value)
		--: is(value, program_source.ProgramSource)
		--: returns(program_source.ProgramSource)
		return ProgramSource_originals[value] or value
	end
	local function wrap(value)
		--: is(value, program_source.ProgramSource)
		--: returns(program_source.ProgramSource)
		local own_list_installed = value.list_installed
		local own_search = value.search
		local own_plan_updates = value.plan_updates
		local own_list_earlier = value.list_earlier
		local kept = {} --: is(kept, List(program_source.ProgramSource))
		local function on() return kept[1] or value end
		local wrapped = {
			list_installed = watching.wrap_async_function(own_list_installed, watching.list(kinds.Installed(watcher)), watcher.began, function(result)
				local call = { does = "program_source.ProgramSource.list_installed", on = on(), result = result } --: is(call, ProgramSource_list_installed)
				return call
			end),
			search = function(given, told)
			local given_noted = watching.text.create_observed_value(given)
			return watching.wrap_list_function(function(own_told) return own_search(watching.text.unwrap(given), own_told) end, kinds.Available(watcher), watcher.began, function(part, result)
				local call = { does = "program_source.ProgramSource.search", on = on(), given = given_noted, part = part, result = result } --: is(call, ProgramSource_search)
				return call
			end, 1)(told)
		end,
			plan_updates = watching.wrap_async_function(own_plan_updates, kind_plan_Plan(watcher), watcher.began, function(result)
				local call = { does = "program_source.ProgramSource.plan_updates", on = on(), result = result } --: is(call, ProgramSource_plan_updates)
				return call
			end),
			list_earlier = own_list_earlier and watching.wrap_async_function(own_list_earlier, watching.list(kind_plan_Snapshot(watcher)), watcher.began, function(result)
				local call = { does = "program_source.ProgramSource.list_earlier", on = on(), result = result } --: is(call, ProgramSource_list_earlier)
				return call
			end) or nil,
		} --: is(wrapped, program_source.ProgramSource)
		kept[1] = wrapped
		ProgramSource_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.ProgramSource(_)
	--: is(_, program_source.ProgramSource)
	--: returns(String)
	return "ProgramSource"
end
function walks.ProgramSource(value, visitor)
	--: is(value, program_source.ProgramSource)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.ProgramSource
	if take then take(value) end
end

function M.Installed(value, watcher)
	--: is(value, program_source.Installed)
	--: is(watcher, Watcher)
	--: returns(program_source.Installed)
	return kinds.Installed(watcher).wrap(value)
end

function M.Available(value, watcher)
	--: is(value, program_source.Available)
	--: is(watcher, Watcher)
	--: returns(program_source.Available)
	return kinds.Available(watcher).wrap(value)
end

function M.ProgramSource(value, watcher)
	--: is(value, program_source.ProgramSource)
	--: is(watcher, Watcher)
	--: returns(program_source.ProgramSource)
	return kinds.ProgramSource(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "plan.Plan.carry_out" then
		plan_watched.visit(call, plan_visitor(visitor))
	elseif call.does == "plan.Plan.discard" then
		plan_watched.visit(call, plan_visitor(visitor))
	elseif call.does == "plan.Snapshot.plan_return" then
		plan_watched.visit(call, plan_visitor(visitor))
	elseif call.does == "program_source.Installed.plan_removal" then
		walks.Installed(call.on, visitor)
		watching.walk_result(walk_plan_Plan)(call.result, visitor)
	elseif call.does == "program_source.Installed.plan_update" then
		walks.Installed(call.on, visitor)
		watching.walk_result(walk_plan_Plan)(call.result, visitor)
	elseif call.does == "program_source.Available.plan_installation" then
		walks.Available(call.on, visitor)
		watching.walk_result(walk_plan_Plan)(call.result, visitor)
	elseif call.does == "program_source.ProgramSource.list_installed" then
		walks.ProgramSource(call.on, visitor)
		watching.walk_result(watching.walk_list(walks.Installed))(call.result, visitor)
	elseif call.does == "program_source.ProgramSource.search" then
		walks.ProgramSource(call.on, visitor)
		watching.walk_result(watching.walk_some(walks.Available))(call.result, visitor)
	elseif call.does == "program_source.ProgramSource.plan_updates" then
		walks.ProgramSource(call.on, visitor)
		watching.walk_result(walk_plan_Plan)(call.result, visitor)
	else
		walks.ProgramSource(call.on, visitor)
		watching.walk_result(watching.walk_list(walk_plan_Snapshot))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "plan.Plan.carry_out" then
		return plan_watched.to_text(call)
	elseif call.does == "plan.Plan.discard" then
		return plan_watched.to_text(call)
	elseif call.does == "plan.Snapshot.plan_return" then
		return plan_watched.to_text(call)
	elseif call.does == "program_source.Installed.plan_removal" then
		return texts.Installed(call.on) .. ": plan_removal()" .. watching.result_text(plan_watched.texts.Plan)(call.result)
	elseif call.does == "program_source.Installed.plan_update" then
		return texts.Installed(call.on) .. ": plan_update()" .. watching.result_text(plan_watched.texts.Plan)(call.result)
	elseif call.does == "program_source.Available.plan_installation" then
		return texts.Available(call.on) .. ": plan_installation()" .. watching.result_text(plan_watched.texts.Plan)(call.result)
	elseif call.does == "program_source.ProgramSource.list_installed" then
		return texts.ProgramSource(call.on) .. ": list_installed()" .. watching.result_text(watching.list_text(texts.Installed))(call.result)
	elseif call.does == "program_source.ProgramSource.search" then
		return texts.ProgramSource(call.on) .. ": search(" .. watching.quoted(call.given) .. ", part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.Available))(call.result)
	elseif call.does == "program_source.ProgramSource.plan_updates" then
		return texts.ProgramSource(call.on) .. ": plan_updates()" .. watching.result_text(plan_watched.texts.Plan)(call.result)
	else
		return texts.ProgramSource(call.on) .. ": list_earlier()" .. watching.result_text(watching.list_text(plan_watched.texts.Snapshot))(call.result)
	end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
