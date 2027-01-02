-- Decides what happens to one entry, from what is declared, what the target has and what both last agreed on.
local entry_states = require("declared_state.declared_entry_state")

local M = {}

--: local DeclaredEntryState = entry_states.DeclaredEntryState
-- state_before_declaration: what the target had when the entry was first declared on this computer.
--: TargetEntrySituation = {
--:   current_declared_state = Optional(DeclaredEntryState), current_target_state = DeclaredEntryState,
--:   agreed_entry_state = Optional(DeclaredEntryState), state_before_declaration = Optional(DeclaredEntryState),
--: }
-- "already in agreement": both have the same. "write to target": the declaration changed. "declare target state": the target changed.
-- "restore state before declaration": the declaration was withdrawn, and the target still has what was declared. "forget agreement": it was withdrawn, and the target has what it should or has
--   been changed since. "conflict": both changed, or they differ and never agreed.
--: TargetEntryDecision = OneOf("already in agreement", "write to target", "declare target state", "restore state before declaration", "forget agreement", "conflict")

function M.decide_target_entry(situation)
	--: is(situation, TargetEntrySituation)
	--: returns(TargetEntryDecision)
	local declared_state, target_state, agreed_state = situation.current_declared_state, situation.current_target_state, situation.agreed_entry_state
	local is_equal = entry_states.are_entry_states_equal
	if not declared_state then
		local earlier_state = situation.state_before_declaration
		if earlier_state and is_equal(target_state, agreed_state) and not is_equal(target_state, earlier_state) then return "restore state before declaration" end
		return "forget agreement"
	end
	if is_equal(declared_state, target_state) then return "already in agreement" end
	if not agreed_state then
		-- Only setting what isn't set overwrites nothing.
		return target_state.discriminator == "entry is absent" and "write to target" or "conflict"
	end
	if is_equal(target_state, agreed_state) then return "write to target" end
	if is_equal(declared_state, agreed_state) then return "declare target state" end
	return "conflict"
end

return M
