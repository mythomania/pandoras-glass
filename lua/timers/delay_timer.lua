-- Waits for a time to pass.
local failures = require("failures")

-- wait_for_duration(duration_ms): Returns true once this time has passed.
local DelayTimer = {} --: is_interface(DelayTimer)
function DelayTimer.wait_for_duration(duration_ms)
	--: is(duration_ms, Number)
	--: returns(True, Nil)
	--: returns(Nil, failures.AccessRevoked)
end
-- What a constructor needs to be given to wait.
--: DelayTimerDependency = { delay_timer = DelayTimer }

return { DelayTimer = DelayTimer }
