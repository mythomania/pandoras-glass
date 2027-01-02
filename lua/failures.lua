-- Failures that the functions of any interface can return. Such a function returns either its results, or nil and the failure.
-- A failure is for code: the app words the message for people.
local M = {}

-- The access through which the function was called has been revoked.
--: AccessRevoked = { discriminator = "access revoked" }
-- Nothing happened, because what does the work can't be reached or isn't running. It can work later.
--: ServiceUnavailable = { discriminator = "service unavailable" }
-- The connection ended or the time ran out before an answer came, so it may have happened. Trying again can do it twice.
--: OutcomeUnknown = { discriminator = "outcome unknown" }
-- Nothing happened, because whoever does the work doesn't allow it.
--: PermissionDenied = { discriminator = "permission denied" }
-- Nothing happened, because whoever does the work answered with an error. rejection_message: for logs; "" if there is none.
--: RequestRejected = { discriminator = "request rejected", rejection_message = String }

M.access_revoked = { discriminator = "access revoked" } --: is(M.access_revoked, AccessRevoked)
M.service_unavailable = { discriminator = "service unavailable" } --: is(M.service_unavailable, ServiceUnavailable)
M.outcome_unknown = { discriminator = "outcome unknown" } --: is(M.outcome_unknown, OutcomeUnknown)
M.permission_denied = { discriminator = "permission denied" } --: is(M.permission_denied, PermissionDenied)

return M
