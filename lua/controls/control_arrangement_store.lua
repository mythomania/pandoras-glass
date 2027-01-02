-- Stores which controls a person has put into one area, and in which order. Each area gets a store of its own.
local failures = require("failures")
local results = require("results")

local M = {}

-- What is stored can't be used, for example because of a mistake in a file that the person has edited. unusable_arrangement_reason: for display.
--: ControlArrangementUnusable = { discriminator = "control arrangement unusable", unusable_arrangement_reason = String }
--: ControlArrangementReadError = OneOf(failures.AccessRevoked, failures.PermissionDenied, failures.RequestRejected, ControlArrangementUnusable)
--: ControlArrangementWriteError = OneOf(failures.AccessRevoked, failures.PermissionDenied, failures.RequestRejected)
-- arranged_control_ids: nil if the person hasn't changed the area, so that its defaults apply. {} if they have removed everything.
--: StoredControlArrangement = { control_arrangement_state_id = String, arranged_control_ids = Optional(List(String)) }

local ControlArrangementStore = {} --: is_interface(ControlArrangementStore)
function ControlArrangementStore.read_control_arrangement()
	--: returns(StoredControlArrangement, Nil)
	--: returns(Nil, ControlArrangementReadError)
end
-- new_arranged_control_ids: nil deletes the arrangement, so that the defaults apply again.
function ControlArrangementStore.replace_control_arrangement(new_arranged_control_ids)
	--: is(new_arranged_control_ids, Optional(List(String)))
	--: returns(StoredControlArrangement, Nil)
	--: returns(Nil, ControlArrangementWriteError)
end
-- Returns the new state's ID as soon as it differs from known_control_arrangement_state_id, which can be at once.
function ControlArrangementStore.await_control_arrangement_change(known_control_arrangement_state_id)
	--: is(known_control_arrangement_state_id, String)
	--: returns(String, Nil)
	--: returns(Nil, ControlArrangementReadError)
end

M.ControlArrangementStore = ControlArrangementStore
M.control_arrangement_store_function_effects = {
	[ControlArrangementStore.read_control_arrangement] = { changes_nothing_observable = true },
	[ControlArrangementStore.replace_control_arrangement] = { is_safe_to_repeat = true },
	[ControlArrangementStore.await_control_arrangement_change] = { changes_nothing_observable = true },
}
--: is(M.control_arrangement_store_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
