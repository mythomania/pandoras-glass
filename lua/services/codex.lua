-- From codex.json. Made by lua/net/from_specifications/module.lua: don't change it here.
local json = require("web.json")
local schema = require("net.schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Hearing = { part = Optional(Function({ Json }, {})), progress = Optional(Function({ Number, Optional(Number) }, {})) }
--: Thread_start_takes = { approvalPolicy = Optional(Json), approvalsReviewer = Optional(OneOf("user", "auto_review", "guardian_subagent")), baseInstructions = Optional(String), config = Optional(Map(String, Json)), cwd = Optional(String), developerInstructions = Optional(String), ephemeral = Optional(Boolean), model = Optional(String), modelProvider = Optional(String), personality = Optional(OneOf("none", "friendly", "pragmatic")), sandbox = Optional(OneOf("read-only", "workspace-write", "danger-full-access")), serviceName = Optional(String), serviceTier = Optional(String), sessionStartSource = Optional(OneOf("startup", "clear")), threadSource = Optional(String) }
--: GitInfo = { branch = Optional(String), originUrl = Optional(String), sha = Optional(String) }
--: ThreadSectionAppearance = { color = Optional(String), icon = Optional(String) }
--: ThreadSection = { appearance = Optional(ThreadSectionAppearance), id = String, name = String }
--: MisalignmentSteer = { message = String }
--: MisalignmentErrorDetails = { detailedExplanation = Optional(String), errorType = Optional(String), reviewTarget = Optional(String), steer = Optional(MisalignmentSteer) }
--: TurnError = { additionalDetails = Optional(String), codexErrorInfo = Optional(Json), message = String, misalignment = Optional(MisalignmentErrorDetails) }
--: Turn = { completedAt = Optional(Number), durationMs = Optional(Number), error = Optional(TurnError), id = String, items = List(Json), itemsView = Optional(Json), rootTurnId = Optional(String), startedAt = Optional(Number), status = String }
--: Thread = { agentNickname = Optional(String), agentRole = Optional(String), cliVersion = String, createdAt = Number, cwd = String, ephemeral = Boolean, forkedFromId = Optional(String), gitInfo = Optional(GitInfo), historyMode = Optional(String), id = String, model = Optional(String), modelProvider = String, name = Optional(String), originator = Optional(String), parentThreadId = Optional(String), path = Optional(String), preview = String, projectId = Optional(String), reasoningEffort = Optional(String), recencyAt = Optional(Number), section = Optional(ThreadSection), sectionEnteredAt = Optional(Number), sessionId = String, source = Json, status = Json, threadSource = Optional(String), turns = List(Turn), updatedAt = Number }
--: Thread_start_gives = { approvalPolicy = Json, approvalsReviewer = String, cwd = String, disabledPluginIds = Optional(List(String)), instructionSources = Optional(List(String)), model = String, modelProvider = String, reasoningEffort = Optional(String), sandbox = Json, serviceTier = Optional(String), thread = Thread }
--: Thread_resume_takes = { approvalPolicy = Optional(Json), approvalsReviewer = Optional(OneOf("user", "auto_review", "guardian_subagent")), baseInstructions = Optional(String), config = Optional(Map(String, Json)), cwd = Optional(String), developerInstructions = Optional(String), excludeTurns = Optional(Boolean), model = Optional(String), modelProvider = Optional(String), personality = Optional(OneOf("none", "friendly", "pragmatic")), sandbox = Optional(OneOf("read-only", "workspace-write", "danger-full-access")), serviceTier = Optional(String), threadId = String }
--: Settings = { developer_instructions = Optional(String), model = String, reasoning_effort = Optional(String) }
--: CollaborationMode = { mode = String, settings = Settings }
--: Thread_resume_gives = { approvalPolicy = Json, approvalsReviewer = String, collaborationMode = Optional(CollaborationMode), cwd = String, disabledPluginIds = Optional(List(String)), instructionSources = Optional(List(String)), itemsBackwardsCursor = Optional(String), model = String, modelProvider = String, reasoningEffort = Optional(String), sandbox = Json, serviceTier = Optional(String), thread = Thread, turnsBackwardsCursor = Optional(String) }
--: Thread_fork_takes = { approvalPolicy = Optional(Json), approvalsReviewer = Optional(OneOf("user", "auto_review", "guardian_subagent")), baseInstructions = Optional(String), config = Optional(Map(String, Json)), cwd = Optional(String), developerInstructions = Optional(String), ephemeral = Optional(Boolean), excludeTurns = Optional(Boolean), lastTurnId = Optional(String), model = Optional(String), modelProvider = Optional(String), sandbox = Optional(OneOf("read-only", "workspace-write", "danger-full-access")), serviceTier = Optional(String), threadId = String, threadSource = Optional(String) }
--: Thread_fork_gives = { approvalPolicy = Json, approvalsReviewer = String, cwd = String, disabledPluginIds = Optional(List(String)), instructionSources = Optional(List(String)), model = String, modelProvider = String, reasoningEffort = Optional(String), sandbox = Json, serviceTier = Optional(String), thread = Thread }
--: TurnToolOutput = { name = String, namespace = Optional(String), output = Json, retain = Optional(Boolean) }
--: Turn_start_takes = { approvalPolicy = Optional(Json), approvalsReviewer = Optional(OneOf("user", "auto_review", "guardian_subagent")), clientUserMessageId = Optional(String), cwd = Optional(String), disabledPluginIds = Optional(List(String)), effort = Optional(String), input = List(Json), model = Optional(String), outputSchema = Optional(Json), parentTurnId = Optional(String), personality = Optional(OneOf("none", "friendly", "pragmatic")), rootTurnId = Optional(String), sandboxPolicy = Optional(Json), serviceTier = Optional(String), serviceTierForTurn = Optional(String), summary = Optional(Json), threadId = String, toolOutput = Optional(TurnToolOutput), turnTrigger = Optional(String) }
--: Turn_start_gives = { turn = Turn }
--: Turn_steer_takes = { clientUserMessageId = Optional(String), expectedTurnId = String, input = List(Json), threadId = String }
--: Turn_steer_gives = { turnId = String }
--: Turn_interrupt_takes = { threadId = String, turnId = String }

function M.is_something(value)
	--: is(value, Optional(Json))
	return value ~= nil and not (type(value) == "table" and value.is == "null")
end
function M.write_any(value)
	--: is(value, Json)
	return value
end
--: is_function(M.write_any, { Json }, { Json })
function M.read_any(value)
	--: is(value, Optional(Json))
	return value
end
--: is_function(M.read_any, { Optional(Json) }, { Optional(Json) })
function M.write_text(value)
	--: is(value, String)
	return value
end
--: is_function(M.write_text, { String }, { Json })
M.read_text = schema.text
function M.write_number(value)
	--: is(value, Number)
	return value
end
--: is_function(M.write_number, { Number }, { Json })
M.read_number = schema.number
function M.write_boolean(value)
	--: is(value, Boolean)
	return value
end
--: is_function(M.write_boolean, { Boolean }, { Json })
function M.read_boolean(value)
	--: is(value, Optional(Json))
	if type(value) == "boolean" then return value end
	return nil
end
--: is_function(M.read_boolean, { Optional(Json) }, { Optional(Boolean) })

function M.write_Map_of_any(value)
	--: is(value, Map(String, Json))
	local fields = {}
	--: is(fields, schema.Fields)
	for name, one in pairs(value) do fields[name] = M.write_any(one) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Map_of_any, { Map(String, Json) }, { Json })
function M.read_Map_of_any(value)
	--: is(value, Optional(Json))
	local fields, own = schema.fields(value), {}
	--: is(own, Map(String, Json))
	if not fields then return nil end
	for name, each in pairs(fields) do
		local one = M.read_any(each)
		if one == nil then return nil end
		own[name] = one
	end
	return own
end
--: is_function(M.read_Map_of_any, { Optional(Json) }, { Optional(Map(String, Json)) })

function M.write_List_of_text(value)
	--: is(value, List(String))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_text(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_text, { List(String) }, { Json })
function M.read_List_of_text(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(String))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_text(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_text, { Optional(Json) }, { Optional(List(String)) })

function M.write_GitInfo(value)
	--: is(value, GitInfo)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.branch
	if v1 ~= nil then fields.branch = M.write_text(v1) end
	local v2 = value.originUrl
	if v2 ~= nil then fields.originUrl = M.write_text(v2) end
	local v3 = value.sha
	if v3 ~= nil then fields.sha = M.write_text(v3) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_GitInfo, { GitInfo }, { Json })
function M.read_GitInfo(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.branch)
	if v1 == nil and M.is_something(fields.branch) then return nil end
	local v2 = M.read_text(fields.originUrl)
	if v2 == nil and M.is_something(fields.originUrl) then return nil end
	local v3 = M.read_text(fields.sha)
	if v3 == nil and M.is_something(fields.sha) then return nil end
	return { branch = v1, originUrl = v2, sha = v3 }
end
--: is_function(M.read_GitInfo, { Optional(Json) }, { Optional(GitInfo) })

function M.write_ThreadSectionAppearance(value)
	--: is(value, ThreadSectionAppearance)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.color
	if v1 ~= nil then fields.color = M.write_text(v1) end
	local v2 = value.icon
	if v2 ~= nil then fields.icon = M.write_text(v2) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_ThreadSectionAppearance, { ThreadSectionAppearance }, { Json })
function M.read_ThreadSectionAppearance(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.color)
	if v1 == nil and M.is_something(fields.color) then return nil end
	local v2 = M.read_text(fields.icon)
	if v2 == nil and M.is_something(fields.icon) then return nil end
	return { color = v1, icon = v2 }
end
--: is_function(M.read_ThreadSectionAppearance, { Optional(Json) }, { Optional(ThreadSectionAppearance) })

function M.write_ThreadSection(value)
	--: is(value, ThreadSection)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.appearance
	if v1 ~= nil then fields.appearance = M.write_ThreadSectionAppearance(v1) end
	fields.id = M.write_text(value.id)
	fields.name = M.write_text(value.name)
	return { is = "object", fields = fields }
end
--: is_function(M.write_ThreadSection, { ThreadSection }, { Json })
function M.read_ThreadSection(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_ThreadSectionAppearance(fields.appearance)
	if v1 == nil and M.is_something(fields.appearance) then return nil end
	local v2 = M.read_text(fields.id)
	if v2 == nil then return nil end
	local v3 = M.read_text(fields.name)
	if v3 == nil then return nil end
	return { appearance = v1, id = v2, name = v3 }
end
--: is_function(M.read_ThreadSection, { Optional(Json) }, { Optional(ThreadSection) })

function M.write_MisalignmentSteer(value)
	--: is(value, MisalignmentSteer)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.message = M.write_text(value.message)
	return { is = "object", fields = fields }
end
--: is_function(M.write_MisalignmentSteer, { MisalignmentSteer }, { Json })
function M.read_MisalignmentSteer(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.message)
	if v1 == nil then return nil end
	return { message = v1 }
end
--: is_function(M.read_MisalignmentSteer, { Optional(Json) }, { Optional(MisalignmentSteer) })

function M.write_MisalignmentErrorDetails(value)
	--: is(value, MisalignmentErrorDetails)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.detailedExplanation
	if v1 ~= nil then fields.detailedExplanation = M.write_text(v1) end
	local v2 = value.errorType
	if v2 ~= nil then fields.errorType = M.write_text(v2) end
	local v3 = value.reviewTarget
	if v3 ~= nil then fields.reviewTarget = M.write_text(v3) end
	local v4 = value.steer
	if v4 ~= nil then fields.steer = M.write_MisalignmentSteer(v4) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_MisalignmentErrorDetails, { MisalignmentErrorDetails }, { Json })
function M.read_MisalignmentErrorDetails(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.detailedExplanation)
	if v1 == nil and M.is_something(fields.detailedExplanation) then return nil end
	local v2 = M.read_text(fields.errorType)
	if v2 == nil and M.is_something(fields.errorType) then return nil end
	local v3 = M.read_text(fields.reviewTarget)
	if v3 == nil and M.is_something(fields.reviewTarget) then return nil end
	local v4 = M.read_MisalignmentSteer(fields.steer)
	if v4 == nil and M.is_something(fields.steer) then return nil end
	return { detailedExplanation = v1, errorType = v2, reviewTarget = v3, steer = v4 }
end
--: is_function(M.read_MisalignmentErrorDetails, { Optional(Json) }, { Optional(MisalignmentErrorDetails) })

function M.write_TurnError(value)
	--: is(value, TurnError)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.additionalDetails
	if v1 ~= nil then fields.additionalDetails = M.write_text(v1) end
	local v2 = value.codexErrorInfo
	if v2 ~= nil then fields.codexErrorInfo = M.write_any(v2) end
	fields.message = M.write_text(value.message)
	local v4 = value.misalignment
	if v4 ~= nil then fields.misalignment = M.write_MisalignmentErrorDetails(v4) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_TurnError, { TurnError }, { Json })
function M.read_TurnError(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.additionalDetails)
	if v1 == nil and M.is_something(fields.additionalDetails) then return nil end
	local v2 = M.read_any(fields.codexErrorInfo)
	if v2 == nil and M.is_something(fields.codexErrorInfo) then return nil end
	local v3 = M.read_text(fields.message)
	if v3 == nil then return nil end
	local v4 = M.read_MisalignmentErrorDetails(fields.misalignment)
	if v4 == nil and M.is_something(fields.misalignment) then return nil end
	return { additionalDetails = v1, codexErrorInfo = v2, message = v3, misalignment = v4 }
end
--: is_function(M.read_TurnError, { Optional(Json) }, { Optional(TurnError) })

function M.write_List_of_any(value)
	--: is(value, List(Json))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_any(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_any, { List(Json) }, { Json })
function M.read_List_of_any(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(Json))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_any(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_any, { Optional(Json) }, { Optional(List(Json)) })

function M.write_Turn(value)
	--: is(value, Turn)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.completedAt
	if v1 ~= nil then fields.completedAt = M.write_number(v1) end
	local v2 = value.durationMs
	if v2 ~= nil then fields.durationMs = M.write_number(v2) end
	local v3 = value.error
	if v3 ~= nil then fields.error = M.write_TurnError(v3) end
	fields.id = M.write_text(value.id)
	fields.items = M.write_List_of_any(value.items)
	local v6 = value.itemsView
	if v6 ~= nil then fields.itemsView = M.write_any(v6) end
	local v7 = value.rootTurnId
	if v7 ~= nil then fields.rootTurnId = M.write_text(v7) end
	local v8 = value.startedAt
	if v8 ~= nil then fields.startedAt = M.write_number(v8) end
	fields.status = M.write_text(value.status)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Turn, { Turn }, { Json })
function M.read_Turn(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.completedAt)
	if v1 == nil and M.is_something(fields.completedAt) then return nil end
	local v2 = M.read_number(fields.durationMs)
	if v2 == nil and M.is_something(fields.durationMs) then return nil end
	local v3 = M.read_TurnError(fields.error)
	if v3 == nil and M.is_something(fields.error) then return nil end
	local v4 = M.read_text(fields.id)
	if v4 == nil then return nil end
	local v5 = M.read_List_of_any(fields.items)
	if v5 == nil then return nil end
	local v6 = M.read_any(fields.itemsView)
	if v6 == nil and M.is_something(fields.itemsView) then return nil end
	local v7 = M.read_text(fields.rootTurnId)
	if v7 == nil and M.is_something(fields.rootTurnId) then return nil end
	local v8 = M.read_number(fields.startedAt)
	if v8 == nil and M.is_something(fields.startedAt) then return nil end
	local v9 = M.read_text(fields.status)
	if v9 == nil then return nil end
	return { completedAt = v1, durationMs = v2, error = v3, id = v4, items = v5, itemsView = v6, rootTurnId = v7, startedAt = v8, status = v9 }
end
--: is_function(M.read_Turn, { Optional(Json) }, { Optional(Turn) })

function M.write_List_of_Turn(value)
	--: is(value, List(Turn))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Turn(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_Turn, { List(Turn) }, { Json })
function M.read_List_of_Turn(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(Turn))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Turn(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_Turn, { Optional(Json) }, { Optional(List(Turn)) })

function M.write_Thread(value)
	--: is(value, Thread)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.agentNickname
	if v1 ~= nil then fields.agentNickname = M.write_text(v1) end
	local v2 = value.agentRole
	if v2 ~= nil then fields.agentRole = M.write_text(v2) end
	fields.cliVersion = M.write_text(value.cliVersion)
	fields.createdAt = M.write_number(value.createdAt)
	fields.cwd = M.write_text(value.cwd)
	fields.ephemeral = M.write_boolean(value.ephemeral)
	local v7 = value.forkedFromId
	if v7 ~= nil then fields.forkedFromId = M.write_text(v7) end
	local v8 = value.gitInfo
	if v8 ~= nil then fields.gitInfo = M.write_GitInfo(v8) end
	local v9 = value.historyMode
	if v9 ~= nil then fields.historyMode = M.write_text(v9) end
	fields.id = M.write_text(value.id)
	local v11 = value.model
	if v11 ~= nil then fields.model = M.write_text(v11) end
	fields.modelProvider = M.write_text(value.modelProvider)
	local v13 = value.name
	if v13 ~= nil then fields.name = M.write_text(v13) end
	local v14 = value.originator
	if v14 ~= nil then fields.originator = M.write_text(v14) end
	local v15 = value.parentThreadId
	if v15 ~= nil then fields.parentThreadId = M.write_text(v15) end
	local v16 = value.path
	if v16 ~= nil then fields.path = M.write_text(v16) end
	fields.preview = M.write_text(value.preview)
	local v18 = value.projectId
	if v18 ~= nil then fields.projectId = M.write_text(v18) end
	local v19 = value.reasoningEffort
	if v19 ~= nil then fields.reasoningEffort = M.write_text(v19) end
	local v20 = value.recencyAt
	if v20 ~= nil then fields.recencyAt = M.write_number(v20) end
	local v21 = value.section
	if v21 ~= nil then fields.section = M.write_ThreadSection(v21) end
	local v22 = value.sectionEnteredAt
	if v22 ~= nil then fields.sectionEnteredAt = M.write_number(v22) end
	fields.sessionId = M.write_text(value.sessionId)
	fields.source = M.write_any(value.source)
	fields.status = M.write_any(value.status)
	local v26 = value.threadSource
	if v26 ~= nil then fields.threadSource = M.write_text(v26) end
	fields.turns = M.write_List_of_Turn(value.turns)
	fields.updatedAt = M.write_number(value.updatedAt)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Thread, { Thread }, { Json })
function M.read_Thread(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.agentNickname)
	if v1 == nil and M.is_something(fields.agentNickname) then return nil end
	local v2 = M.read_text(fields.agentRole)
	if v2 == nil and M.is_something(fields.agentRole) then return nil end
	local v3 = M.read_text(fields.cliVersion)
	if v3 == nil then return nil end
	local v4 = M.read_number(fields.createdAt)
	if v4 == nil then return nil end
	local v5 = M.read_text(fields.cwd)
	if v5 == nil then return nil end
	local v6 = M.read_boolean(fields.ephemeral)
	if v6 == nil then return nil end
	local v7 = M.read_text(fields.forkedFromId)
	if v7 == nil and M.is_something(fields.forkedFromId) then return nil end
	local v8 = M.read_GitInfo(fields.gitInfo)
	if v8 == nil and M.is_something(fields.gitInfo) then return nil end
	local v9 = M.read_text(fields.historyMode)
	if v9 == nil and M.is_something(fields.historyMode) then return nil end
	local v10 = M.read_text(fields.id)
	if v10 == nil then return nil end
	local v11 = M.read_text(fields.model)
	if v11 == nil and M.is_something(fields.model) then return nil end
	local v12 = M.read_text(fields.modelProvider)
	if v12 == nil then return nil end
	local v13 = M.read_text(fields.name)
	if v13 == nil and M.is_something(fields.name) then return nil end
	local v14 = M.read_text(fields.originator)
	if v14 == nil and M.is_something(fields.originator) then return nil end
	local v15 = M.read_text(fields.parentThreadId)
	if v15 == nil and M.is_something(fields.parentThreadId) then return nil end
	local v16 = M.read_text(fields.path)
	if v16 == nil and M.is_something(fields.path) then return nil end
	local v17 = M.read_text(fields.preview)
	if v17 == nil then return nil end
	local v18 = M.read_text(fields.projectId)
	if v18 == nil and M.is_something(fields.projectId) then return nil end
	local v19 = M.read_text(fields.reasoningEffort)
	if v19 == nil and M.is_something(fields.reasoningEffort) then return nil end
	local v20 = M.read_number(fields.recencyAt)
	if v20 == nil and M.is_something(fields.recencyAt) then return nil end
	local v21 = M.read_ThreadSection(fields.section)
	if v21 == nil and M.is_something(fields.section) then return nil end
	local v22 = M.read_number(fields.sectionEnteredAt)
	if v22 == nil and M.is_something(fields.sectionEnteredAt) then return nil end
	local v23 = M.read_text(fields.sessionId)
	if v23 == nil then return nil end
	local v24 = M.read_any(fields.source)
	if v24 == nil then return nil end
	local v25 = M.read_any(fields.status)
	if v25 == nil then return nil end
	local v26 = M.read_text(fields.threadSource)
	if v26 == nil and M.is_something(fields.threadSource) then return nil end
	local v27 = M.read_List_of_Turn(fields.turns)
	if v27 == nil then return nil end
	local v28 = M.read_number(fields.updatedAt)
	if v28 == nil then return nil end
	return { agentNickname = v1, agentRole = v2, cliVersion = v3, createdAt = v4, cwd = v5, ephemeral = v6, forkedFromId = v7, gitInfo = v8, historyMode = v9, id = v10, model = v11, modelProvider = v12, name = v13, originator = v14, parentThreadId = v15, path = v16, preview = v17, projectId = v18, reasoningEffort = v19, recencyAt = v20, section = v21, sectionEnteredAt = v22, sessionId = v23, source = v24, status = v25, threadSource = v26, turns = v27, updatedAt = v28 }
end
--: is_function(M.read_Thread, { Optional(Json) }, { Optional(Thread) })

function M.write_Thread_start_gives(value)
	--: is(value, Thread_start_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.approvalPolicy = M.write_any(value.approvalPolicy)
	fields.approvalsReviewer = M.write_text(value.approvalsReviewer)
	fields.cwd = M.write_text(value.cwd)
	local v4 = value.disabledPluginIds
	if v4 ~= nil then fields.disabledPluginIds = M.write_List_of_text(v4) end
	local v5 = value.instructionSources
	if v5 ~= nil then fields.instructionSources = M.write_List_of_text(v5) end
	fields.model = M.write_text(value.model)
	fields.modelProvider = M.write_text(value.modelProvider)
	local v8 = value.reasoningEffort
	if v8 ~= nil then fields.reasoningEffort = M.write_text(v8) end
	fields.sandbox = M.write_any(value.sandbox)
	local v10 = value.serviceTier
	if v10 ~= nil then fields.serviceTier = M.write_text(v10) end
	fields.thread = M.write_Thread(value.thread)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Thread_start_gives, { Thread_start_gives }, { Json })
function M.read_Thread_start_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_any(fields.approvalPolicy)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.approvalsReviewer)
	if v2 == nil then return nil end
	local v3 = M.read_text(fields.cwd)
	if v3 == nil then return nil end
	local v4 = M.read_List_of_text(fields.disabledPluginIds)
	if v4 == nil and M.is_something(fields.disabledPluginIds) then return nil end
	local v5 = M.read_List_of_text(fields.instructionSources)
	if v5 == nil and M.is_something(fields.instructionSources) then return nil end
	local v6 = M.read_text(fields.model)
	if v6 == nil then return nil end
	local v7 = M.read_text(fields.modelProvider)
	if v7 == nil then return nil end
	local v8 = M.read_text(fields.reasoningEffort)
	if v8 == nil and M.is_something(fields.reasoningEffort) then return nil end
	local v9 = M.read_any(fields.sandbox)
	if v9 == nil then return nil end
	local v10 = M.read_text(fields.serviceTier)
	if v10 == nil and M.is_something(fields.serviceTier) then return nil end
	local v11 = M.read_Thread(fields.thread)
	if v11 == nil then return nil end
	return { approvalPolicy = v1, approvalsReviewer = v2, cwd = v3, disabledPluginIds = v4, instructionSources = v5, model = v6, modelProvider = v7, reasoningEffort = v8, sandbox = v9, serviceTier = v10, thread = v11 }
end
--: is_function(M.read_Thread_start_gives, { Optional(Json) }, { Optional(Thread_start_gives) })

function M.write_Settings(value)
	--: is(value, Settings)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.developer_instructions
	if v1 ~= nil then fields.developer_instructions = M.write_text(v1) end
	fields.model = M.write_text(value.model)
	local v3 = value.reasoning_effort
	if v3 ~= nil then fields.reasoning_effort = M.write_text(v3) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Settings, { Settings }, { Json })
function M.read_Settings(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.developer_instructions)
	if v1 == nil and M.is_something(fields.developer_instructions) then return nil end
	local v2 = M.read_text(fields.model)
	if v2 == nil then return nil end
	local v3 = M.read_text(fields.reasoning_effort)
	if v3 == nil and M.is_something(fields.reasoning_effort) then return nil end
	return { developer_instructions = v1, model = v2, reasoning_effort = v3 }
end
--: is_function(M.read_Settings, { Optional(Json) }, { Optional(Settings) })

function M.write_CollaborationMode(value)
	--: is(value, CollaborationMode)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.mode = M.write_text(value.mode)
	fields.settings = M.write_Settings(value.settings)
	return { is = "object", fields = fields }
end
--: is_function(M.write_CollaborationMode, { CollaborationMode }, { Json })
function M.read_CollaborationMode(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.mode)
	if v1 == nil then return nil end
	local v2 = M.read_Settings(fields.settings)
	if v2 == nil then return nil end
	return { mode = v1, settings = v2 }
end
--: is_function(M.read_CollaborationMode, { Optional(Json) }, { Optional(CollaborationMode) })

function M.write_Thread_resume_gives(value)
	--: is(value, Thread_resume_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.approvalPolicy = M.write_any(value.approvalPolicy)
	fields.approvalsReviewer = M.write_text(value.approvalsReviewer)
	local v3 = value.collaborationMode
	if v3 ~= nil then fields.collaborationMode = M.write_CollaborationMode(v3) end
	fields.cwd = M.write_text(value.cwd)
	local v5 = value.disabledPluginIds
	if v5 ~= nil then fields.disabledPluginIds = M.write_List_of_text(v5) end
	local v6 = value.instructionSources
	if v6 ~= nil then fields.instructionSources = M.write_List_of_text(v6) end
	local v7 = value.itemsBackwardsCursor
	if v7 ~= nil then fields.itemsBackwardsCursor = M.write_text(v7) end
	fields.model = M.write_text(value.model)
	fields.modelProvider = M.write_text(value.modelProvider)
	local v10 = value.reasoningEffort
	if v10 ~= nil then fields.reasoningEffort = M.write_text(v10) end
	fields.sandbox = M.write_any(value.sandbox)
	local v12 = value.serviceTier
	if v12 ~= nil then fields.serviceTier = M.write_text(v12) end
	fields.thread = M.write_Thread(value.thread)
	local v14 = value.turnsBackwardsCursor
	if v14 ~= nil then fields.turnsBackwardsCursor = M.write_text(v14) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Thread_resume_gives, { Thread_resume_gives }, { Json })
function M.read_Thread_resume_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_any(fields.approvalPolicy)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.approvalsReviewer)
	if v2 == nil then return nil end
	local v3 = M.read_CollaborationMode(fields.collaborationMode)
	if v3 == nil and M.is_something(fields.collaborationMode) then return nil end
	local v4 = M.read_text(fields.cwd)
	if v4 == nil then return nil end
	local v5 = M.read_List_of_text(fields.disabledPluginIds)
	if v5 == nil and M.is_something(fields.disabledPluginIds) then return nil end
	local v6 = M.read_List_of_text(fields.instructionSources)
	if v6 == nil and M.is_something(fields.instructionSources) then return nil end
	local v7 = M.read_text(fields.itemsBackwardsCursor)
	if v7 == nil and M.is_something(fields.itemsBackwardsCursor) then return nil end
	local v8 = M.read_text(fields.model)
	if v8 == nil then return nil end
	local v9 = M.read_text(fields.modelProvider)
	if v9 == nil then return nil end
	local v10 = M.read_text(fields.reasoningEffort)
	if v10 == nil and M.is_something(fields.reasoningEffort) then return nil end
	local v11 = M.read_any(fields.sandbox)
	if v11 == nil then return nil end
	local v12 = M.read_text(fields.serviceTier)
	if v12 == nil and M.is_something(fields.serviceTier) then return nil end
	local v13 = M.read_Thread(fields.thread)
	if v13 == nil then return nil end
	local v14 = M.read_text(fields.turnsBackwardsCursor)
	if v14 == nil and M.is_something(fields.turnsBackwardsCursor) then return nil end
	return { approvalPolicy = v1, approvalsReviewer = v2, collaborationMode = v3, cwd = v4, disabledPluginIds = v5, instructionSources = v6, itemsBackwardsCursor = v7, model = v8, modelProvider = v9, reasoningEffort = v10, sandbox = v11, serviceTier = v12, thread = v13, turnsBackwardsCursor = v14 }
end
--: is_function(M.read_Thread_resume_gives, { Optional(Json) }, { Optional(Thread_resume_gives) })

function M.write_Thread_fork_gives(value)
	--: is(value, Thread_fork_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.approvalPolicy = M.write_any(value.approvalPolicy)
	fields.approvalsReviewer = M.write_text(value.approvalsReviewer)
	fields.cwd = M.write_text(value.cwd)
	local v4 = value.disabledPluginIds
	if v4 ~= nil then fields.disabledPluginIds = M.write_List_of_text(v4) end
	local v5 = value.instructionSources
	if v5 ~= nil then fields.instructionSources = M.write_List_of_text(v5) end
	fields.model = M.write_text(value.model)
	fields.modelProvider = M.write_text(value.modelProvider)
	local v8 = value.reasoningEffort
	if v8 ~= nil then fields.reasoningEffort = M.write_text(v8) end
	fields.sandbox = M.write_any(value.sandbox)
	local v10 = value.serviceTier
	if v10 ~= nil then fields.serviceTier = M.write_text(v10) end
	fields.thread = M.write_Thread(value.thread)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Thread_fork_gives, { Thread_fork_gives }, { Json })
function M.read_Thread_fork_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_any(fields.approvalPolicy)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.approvalsReviewer)
	if v2 == nil then return nil end
	local v3 = M.read_text(fields.cwd)
	if v3 == nil then return nil end
	local v4 = M.read_List_of_text(fields.disabledPluginIds)
	if v4 == nil and M.is_something(fields.disabledPluginIds) then return nil end
	local v5 = M.read_List_of_text(fields.instructionSources)
	if v5 == nil and M.is_something(fields.instructionSources) then return nil end
	local v6 = M.read_text(fields.model)
	if v6 == nil then return nil end
	local v7 = M.read_text(fields.modelProvider)
	if v7 == nil then return nil end
	local v8 = M.read_text(fields.reasoningEffort)
	if v8 == nil and M.is_something(fields.reasoningEffort) then return nil end
	local v9 = M.read_any(fields.sandbox)
	if v9 == nil then return nil end
	local v10 = M.read_text(fields.serviceTier)
	if v10 == nil and M.is_something(fields.serviceTier) then return nil end
	local v11 = M.read_Thread(fields.thread)
	if v11 == nil then return nil end
	return { approvalPolicy = v1, approvalsReviewer = v2, cwd = v3, disabledPluginIds = v4, instructionSources = v5, model = v6, modelProvider = v7, reasoningEffort = v8, sandbox = v9, serviceTier = v10, thread = v11 }
end
--: is_function(M.read_Thread_fork_gives, { Optional(Json) }, { Optional(Thread_fork_gives) })

function M.write_TurnToolOutput(value)
	--: is(value, TurnToolOutput)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.name = M.write_text(value.name)
	local v2 = value.namespace
	if v2 ~= nil then fields.namespace = M.write_text(v2) end
	fields.output = M.write_any(value.output)
	local v4 = value.retain
	if v4 ~= nil then fields.retain = M.write_boolean(v4) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_TurnToolOutput, { TurnToolOutput }, { Json })
function M.read_TurnToolOutput(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.name)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.namespace)
	if v2 == nil and M.is_something(fields.namespace) then return nil end
	local v3 = M.read_any(fields.output)
	if v3 == nil then return nil end
	local v4 = M.read_boolean(fields.retain)
	if v4 == nil and M.is_something(fields.retain) then return nil end
	return { name = v1, namespace = v2, output = v3, retain = v4 }
end
--: is_function(M.read_TurnToolOutput, { Optional(Json) }, { Optional(TurnToolOutput) })

function M.write_Turn_start_gives(value)
	--: is(value, Turn_start_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.turn = M.write_Turn(value.turn)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Turn_start_gives, { Turn_start_gives }, { Json })
function M.read_Turn_start_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Turn(fields.turn)
	if v1 == nil then return nil end
	return { turn = v1 }
end
--: is_function(M.read_Turn_start_gives, { Optional(Json) }, { Optional(Turn_start_gives) })

function M.write_Turn_steer_gives(value)
	--: is(value, Turn_steer_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.turnId = M.write_text(value.turnId)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Turn_steer_gives, { Turn_steer_gives }, { Json })
function M.read_Turn_steer_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.turnId)
	if v1 == nil then return nil end
	return { turnId = v1 }
end
--: is_function(M.read_Turn_steer_gives, { Optional(Json) }, { Optional(Turn_steer_gives) })

function M.thread_start(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Thread_start_takes)
	--: is(done, Function({ Optional(Thread_start_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	local v1 = arguments.approvalPolicy
	if v1 ~= nil then own.approvalPolicy = M.write_any(v1) end
	local v2 = arguments.approvalsReviewer
	if v2 ~= nil then own.approvalsReviewer = M.write_text(v2) end
	local v3 = arguments.baseInstructions
	if v3 ~= nil then own.baseInstructions = M.write_text(v3) end
	local v4 = arguments.config
	if v4 ~= nil then own.config = M.write_Map_of_any(v4) end
	local v5 = arguments.cwd
	if v5 ~= nil then own.cwd = M.write_text(v5) end
	local v6 = arguments.developerInstructions
	if v6 ~= nil then own.developerInstructions = M.write_text(v6) end
	local v7 = arguments.ephemeral
	if v7 ~= nil then own.ephemeral = M.write_boolean(v7) end
	local v8 = arguments.model
	if v8 ~= nil then own.model = M.write_text(v8) end
	local v9 = arguments.modelProvider
	if v9 ~= nil then own.modelProvider = M.write_text(v9) end
	local v10 = arguments.personality
	if v10 ~= nil then own.personality = M.write_text(v10) end
	local v11 = arguments.sandbox
	if v11 ~= nil then own.sandbox = M.write_text(v11) end
	local v12 = arguments.serviceName
	if v12 ~= nil then own.serviceName = M.write_text(v12) end
	local v13 = arguments.serviceTier
	if v13 ~= nil then own.serviceTier = M.write_text(v13) end
	local v14 = arguments.sessionStartSource
	if v14 ~= nil then own.sessionStartSource = M.write_text(v14) end
	local v15 = arguments.threadSource
	if v15 ~= nil then own.threadSource = M.write_text(v15) end
	return connection.call("thread/start", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Thread_start_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.thread_start, { services.Connection, Thread_start_takes, Function({ Optional(Thread_start_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.thread_resume(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Thread_resume_takes)
	--: is(done, Function({ Optional(Thread_resume_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	local v1 = arguments.approvalPolicy
	if v1 ~= nil then own.approvalPolicy = M.write_any(v1) end
	local v2 = arguments.approvalsReviewer
	if v2 ~= nil then own.approvalsReviewer = M.write_text(v2) end
	local v3 = arguments.baseInstructions
	if v3 ~= nil then own.baseInstructions = M.write_text(v3) end
	local v4 = arguments.config
	if v4 ~= nil then own.config = M.write_Map_of_any(v4) end
	local v5 = arguments.cwd
	if v5 ~= nil then own.cwd = M.write_text(v5) end
	local v6 = arguments.developerInstructions
	if v6 ~= nil then own.developerInstructions = M.write_text(v6) end
	local v7 = arguments.excludeTurns
	if v7 ~= nil then own.excludeTurns = M.write_boolean(v7) end
	local v8 = arguments.model
	if v8 ~= nil then own.model = M.write_text(v8) end
	local v9 = arguments.modelProvider
	if v9 ~= nil then own.modelProvider = M.write_text(v9) end
	local v10 = arguments.personality
	if v10 ~= nil then own.personality = M.write_text(v10) end
	local v11 = arguments.sandbox
	if v11 ~= nil then own.sandbox = M.write_text(v11) end
	local v12 = arguments.serviceTier
	if v12 ~= nil then own.serviceTier = M.write_text(v12) end
	own.threadId = M.write_text(arguments.threadId)
	return connection.call("thread/resume", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Thread_resume_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.thread_resume, { services.Connection, Thread_resume_takes, Function({ Optional(Thread_resume_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.thread_fork(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Thread_fork_takes)
	--: is(done, Function({ Optional(Thread_fork_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	local v1 = arguments.approvalPolicy
	if v1 ~= nil then own.approvalPolicy = M.write_any(v1) end
	local v2 = arguments.approvalsReviewer
	if v2 ~= nil then own.approvalsReviewer = M.write_text(v2) end
	local v3 = arguments.baseInstructions
	if v3 ~= nil then own.baseInstructions = M.write_text(v3) end
	local v4 = arguments.config
	if v4 ~= nil then own.config = M.write_Map_of_any(v4) end
	local v5 = arguments.cwd
	if v5 ~= nil then own.cwd = M.write_text(v5) end
	local v6 = arguments.developerInstructions
	if v6 ~= nil then own.developerInstructions = M.write_text(v6) end
	local v7 = arguments.ephemeral
	if v7 ~= nil then own.ephemeral = M.write_boolean(v7) end
	local v8 = arguments.excludeTurns
	if v8 ~= nil then own.excludeTurns = M.write_boolean(v8) end
	local v9 = arguments.lastTurnId
	if v9 ~= nil then own.lastTurnId = M.write_text(v9) end
	local v10 = arguments.model
	if v10 ~= nil then own.model = M.write_text(v10) end
	local v11 = arguments.modelProvider
	if v11 ~= nil then own.modelProvider = M.write_text(v11) end
	local v12 = arguments.sandbox
	if v12 ~= nil then own.sandbox = M.write_text(v12) end
	local v13 = arguments.serviceTier
	if v13 ~= nil then own.serviceTier = M.write_text(v13) end
	own.threadId = M.write_text(arguments.threadId)
	local v15 = arguments.threadSource
	if v15 ~= nil then own.threadSource = M.write_text(v15) end
	return connection.call("thread/fork", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Thread_fork_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.thread_fork, { services.Connection, Thread_fork_takes, Function({ Optional(Thread_fork_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.turn_start(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Turn_start_takes)
	--: is(done, Function({ Optional(Turn_start_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	local v1 = arguments.approvalPolicy
	if v1 ~= nil then own.approvalPolicy = M.write_any(v1) end
	local v2 = arguments.approvalsReviewer
	if v2 ~= nil then own.approvalsReviewer = M.write_text(v2) end
	local v3 = arguments.clientUserMessageId
	if v3 ~= nil then own.clientUserMessageId = M.write_text(v3) end
	local v4 = arguments.cwd
	if v4 ~= nil then own.cwd = M.write_text(v4) end
	local v5 = arguments.disabledPluginIds
	if v5 ~= nil then own.disabledPluginIds = M.write_List_of_text(v5) end
	local v6 = arguments.effort
	if v6 ~= nil then own.effort = M.write_text(v6) end
	own.input = M.write_List_of_any(arguments.input)
	local v8 = arguments.model
	if v8 ~= nil then own.model = M.write_text(v8) end
	local v9 = arguments.outputSchema
	if v9 ~= nil then own.outputSchema = M.write_any(v9) end
	local v10 = arguments.parentTurnId
	if v10 ~= nil then own.parentTurnId = M.write_text(v10) end
	local v11 = arguments.personality
	if v11 ~= nil then own.personality = M.write_text(v11) end
	local v12 = arguments.rootTurnId
	if v12 ~= nil then own.rootTurnId = M.write_text(v12) end
	local v13 = arguments.sandboxPolicy
	if v13 ~= nil then own.sandboxPolicy = M.write_any(v13) end
	local v14 = arguments.serviceTier
	if v14 ~= nil then own.serviceTier = M.write_text(v14) end
	local v15 = arguments.serviceTierForTurn
	if v15 ~= nil then own.serviceTierForTurn = M.write_text(v15) end
	local v16 = arguments.summary
	if v16 ~= nil then own.summary = M.write_any(v16) end
	own.threadId = M.write_text(arguments.threadId)
	local v18 = arguments.toolOutput
	if v18 ~= nil then own.toolOutput = M.write_TurnToolOutput(v18) end
	local v19 = arguments.turnTrigger
	if v19 ~= nil then own.turnTrigger = M.write_text(v19) end
	return connection.call("turn/start", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Turn_start_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.turn_start, { services.Connection, Turn_start_takes, Function({ Optional(Turn_start_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.turn_steer(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Turn_steer_takes)
	--: is(done, Function({ Optional(Turn_steer_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	local v1 = arguments.clientUserMessageId
	if v1 ~= nil then own.clientUserMessageId = M.write_text(v1) end
	own.expectedTurnId = M.write_text(arguments.expectedTurnId)
	own.input = M.write_List_of_any(arguments.input)
	own.threadId = M.write_text(arguments.threadId)
	return connection.call("turn/steer", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Turn_steer_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.turn_steer, { services.Connection, Turn_steer_takes, Function({ Optional(Turn_steer_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.turn_interrupt(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Turn_interrupt_takes)
	--: is(done, Function({ Optional(Map(String, Json)), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.threadId = M.write_text(arguments.threadId)
	own.turnId = M.write_text(arguments.turnId)
	return connection.call("turn/interrupt", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Map_of_any(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.turn_interrupt, { services.Connection, Turn_interrupt_takes, Function({ Optional(Map(String, Json)), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

return M
