-- From codex.json. Made by lua/net/from_specifications/generate_module.lua: don't change it here.
local json = require("web.json")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Thread_start_arguments = { approvalPolicy = Optional(Json), approvalsReviewer = Optional(OneOf("user", "auto_review", "guardian_subagent")), baseInstructions = Optional(String), config = Optional(Map(String, Json)), cwd = Optional(String), developerInstructions = Optional(String), ephemeral = Optional(Boolean), model = Optional(String), modelProvider = Optional(String), personality = Optional(OneOf("none", "friendly", "pragmatic")), sandbox = Optional(OneOf("read-only", "workspace-write", "danger-full-access")), serviceName = Optional(String), serviceTier = Optional(String), sessionStartSource = Optional(OneOf("startup", "clear")), threadSource = Optional(String) }
--: GitInfo = { branch = Optional(String), originUrl = Optional(String), sha = Optional(String) }
--: ThreadSectionAppearance = { color = Optional(String), icon = Optional(String) }
--: ThreadSection = { appearance = Optional(ThreadSectionAppearance), id = String, name = String }
--: MisalignmentSteer = { message = String }
--: MisalignmentErrorDetails = { detailedExplanation = Optional(String), errorType = Optional(String), reviewTarget = Optional(String), steer = Optional(MisalignmentSteer) }
--: TurnError = { additionalDetails = Optional(String), codexErrorInfo = Optional(Json), message = String, misalignment = Optional(MisalignmentErrorDetails) }
--: Turn = { completedAt = Optional(Number), durationMs = Optional(Number), error = Optional(TurnError), id = String, items = List(Json), itemsView = Optional(Json), rootTurnId = Optional(String), startedAt = Optional(Number), status = String }
--: Thread = { agentNickname = Optional(String), agentRole = Optional(String), cliVersion = String, createdAt = Number, cwd = String, ephemeral = Boolean, forkedFromId = Optional(String), gitInfo = Optional(GitInfo), historyMode = Optional(String), id = String, model = Optional(String), modelProvider = String, name = Optional(String), originator = Optional(String), parentThreadId = Optional(String), path = Optional(String), preview = String, projectId = Optional(String), reasoningEffort = Optional(String), recencyAt = Optional(Number), section = Optional(ThreadSection), sectionEnteredAt = Optional(Number), sessionId = String, source = Json, status = Json, threadSource = Optional(String), turns = List(Turn), updatedAt = Number }
--: Thread_start_result = { approvalPolicy = Json, approvalsReviewer = String, cwd = String, disabledPluginIds = Optional(List(String)), instructionSources = Optional(List(String)), model = String, modelProvider = String, reasoningEffort = Optional(String), sandbox = Json, serviceTier = Optional(String), thread = Thread }
--: Thread_resume_arguments = { approvalPolicy = Optional(Json), approvalsReviewer = Optional(OneOf("user", "auto_review", "guardian_subagent")), baseInstructions = Optional(String), config = Optional(Map(String, Json)), cwd = Optional(String), developerInstructions = Optional(String), excludeTurns = Optional(Boolean), model = Optional(String), modelProvider = Optional(String), personality = Optional(OneOf("none", "friendly", "pragmatic")), sandbox = Optional(OneOf("read-only", "workspace-write", "danger-full-access")), serviceTier = Optional(String), threadId = String }
--: Settings = { developer_instructions = Optional(String), model = String, reasoning_effort = Optional(String) }
--: CollaborationMode = { mode = String, settings = Settings }
--: Thread_resume_result = { approvalPolicy = Json, approvalsReviewer = String, collaborationMode = Optional(CollaborationMode), cwd = String, disabledPluginIds = Optional(List(String)), instructionSources = Optional(List(String)), itemsBackwardsCursor = Optional(String), model = String, modelProvider = String, reasoningEffort = Optional(String), sandbox = Json, serviceTier = Optional(String), thread = Thread, turnsBackwardsCursor = Optional(String) }
--: Thread_fork_arguments = { approvalPolicy = Optional(Json), approvalsReviewer = Optional(OneOf("user", "auto_review", "guardian_subagent")), baseInstructions = Optional(String), config = Optional(Map(String, Json)), cwd = Optional(String), developerInstructions = Optional(String), ephemeral = Optional(Boolean), excludeTurns = Optional(Boolean), lastTurnId = Optional(String), model = Optional(String), modelProvider = Optional(String), sandbox = Optional(OneOf("read-only", "workspace-write", "danger-full-access")), serviceTier = Optional(String), threadId = String, threadSource = Optional(String) }
--: Thread_fork_result = { approvalPolicy = Json, approvalsReviewer = String, cwd = String, disabledPluginIds = Optional(List(String)), instructionSources = Optional(List(String)), model = String, modelProvider = String, reasoningEffort = Optional(String), sandbox = Json, serviceTier = Optional(String), thread = Thread }
--: TurnToolOutput = { name = String, namespace = Optional(String), output = Json, retain = Optional(Boolean) }
--: Turn_start_arguments = { approvalPolicy = Optional(Json), approvalsReviewer = Optional(OneOf("user", "auto_review", "guardian_subagent")), clientUserMessageId = Optional(String), cwd = Optional(String), disabledPluginIds = Optional(List(String)), effort = Optional(String), input = List(Json), model = Optional(String), outputSchema = Optional(Json), parentTurnId = Optional(String), personality = Optional(OneOf("none", "friendly", "pragmatic")), rootTurnId = Optional(String), sandboxPolicy = Optional(Json), serviceTier = Optional(String), serviceTierForTurn = Optional(String), summary = Optional(Json), threadId = String, toolOutput = Optional(TurnToolOutput), turnTrigger = Optional(String) }
--: Turn_start_result = { turn = Turn }
--: Turn_steer_arguments = { clientUserMessageId = Optional(String), expectedTurnId = String, input = List(Json), threadId = String }
--: Turn_steer_result = { turnId = String }
--: Turn_interrupt_arguments = { threadId = String, turnId = String }

function M.is_not_null(value)
	--: is(value, Optional(Json))
	--: returns(Boolean)
	return value ~= nil and not (type(value) == "table" and value.discriminator == "null")
end
function M.json_from_any(value)
	--: is(value, Json)
	--: returns(Json)
	return value
end
function M.any_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Json))
	return value
end
function M.json_from_text(value)
	--: is(value, String)
	--: returns(Json)
	return value
end
M.text_from_json = schema.text_from_json
function M.json_from_number(value)
	--: is(value, Number)
	--: returns(Json)
	return value
end
M.number_from_json = schema.number_from_json
function M.json_from_boolean(value)
	--: is(value, Boolean)
	--: returns(Json)
	return value
end
function M.boolean_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Boolean))
	if type(value) == "boolean" then return value end
	return nil
end

function M.json_from_Map_of_any(value)
	--: is(value, Map(String, Json))
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	for name, field_value in pairs(value) do fields[name] = M.json_from_any(field_value) end
	return { discriminator = "object", fields = fields }
end
function M.Map_of_any_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Map(String, Json)))
	local fields, map = schema.fields_from_json(value), {}
	--: is(map, Map(String, Json))
	if not fields then return nil end
	for name, field in pairs(fields) do
		local field_value = M.any_from_json(field)
		if field_value == nil then return nil end
		map[name] = field_value
	end
	return map
end

function M.json_from_List_of_text(value)
	--: is(value, List(String))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_text(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_text_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(String)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(String))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.text_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_GitInfo(value)
	--: is(value, GitInfo)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.branch
	if value_1 ~= nil then fields.branch = M.json_from_text(value_1) end
	local value_2 = value.originUrl
	if value_2 ~= nil then fields.originUrl = M.json_from_text(value_2) end
	local value_3 = value.sha
	if value_3 ~= nil then fields.sha = M.json_from_text(value_3) end
	return { discriminator = "object", fields = fields }
end
function M.GitInfo_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GitInfo))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.branch)
	if value_1 == nil and M.is_not_null(fields.branch) then return nil end
	local value_2 = M.text_from_json(fields.originUrl)
	if value_2 == nil and M.is_not_null(fields.originUrl) then return nil end
	local value_3 = M.text_from_json(fields.sha)
	if value_3 == nil and M.is_not_null(fields.sha) then return nil end
	return { branch = value_1, originUrl = value_2, sha = value_3 }
end

function M.json_from_ThreadSectionAppearance(value)
	--: is(value, ThreadSectionAppearance)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.color
	if value_1 ~= nil then fields.color = M.json_from_text(value_1) end
	local value_2 = value.icon
	if value_2 ~= nil then fields.icon = M.json_from_text(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.ThreadSectionAppearance_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(ThreadSectionAppearance))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.color)
	if value_1 == nil and M.is_not_null(fields.color) then return nil end
	local value_2 = M.text_from_json(fields.icon)
	if value_2 == nil and M.is_not_null(fields.icon) then return nil end
	return { color = value_1, icon = value_2 }
end

function M.json_from_ThreadSection(value)
	--: is(value, ThreadSection)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.appearance
	if value_1 ~= nil then fields.appearance = M.json_from_ThreadSectionAppearance(value_1) end
	fields.id = M.json_from_text(value.id)
	fields.name = M.json_from_text(value.name)
	return { discriminator = "object", fields = fields }
end
function M.ThreadSection_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(ThreadSection))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.ThreadSectionAppearance_from_json(fields.appearance)
	if value_1 == nil and M.is_not_null(fields.appearance) then return nil end
	local value_2 = M.text_from_json(fields.id)
	if value_2 == nil then return nil end
	local value_3 = M.text_from_json(fields.name)
	if value_3 == nil then return nil end
	return { appearance = value_1, id = value_2, name = value_3 }
end

function M.json_from_MisalignmentSteer(value)
	--: is(value, MisalignmentSteer)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.message = M.json_from_text(value.message)
	return { discriminator = "object", fields = fields }
end
function M.MisalignmentSteer_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(MisalignmentSteer))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.message)
	if value_1 == nil then return nil end
	return { message = value_1 }
end

function M.json_from_MisalignmentErrorDetails(value)
	--: is(value, MisalignmentErrorDetails)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.detailedExplanation
	if value_1 ~= nil then fields.detailedExplanation = M.json_from_text(value_1) end
	local value_2 = value.errorType
	if value_2 ~= nil then fields.errorType = M.json_from_text(value_2) end
	local value_3 = value.reviewTarget
	if value_3 ~= nil then fields.reviewTarget = M.json_from_text(value_3) end
	local value_4 = value.steer
	if value_4 ~= nil then fields.steer = M.json_from_MisalignmentSteer(value_4) end
	return { discriminator = "object", fields = fields }
end
function M.MisalignmentErrorDetails_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(MisalignmentErrorDetails))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.detailedExplanation)
	if value_1 == nil and M.is_not_null(fields.detailedExplanation) then return nil end
	local value_2 = M.text_from_json(fields.errorType)
	if value_2 == nil and M.is_not_null(fields.errorType) then return nil end
	local value_3 = M.text_from_json(fields.reviewTarget)
	if value_3 == nil and M.is_not_null(fields.reviewTarget) then return nil end
	local value_4 = M.MisalignmentSteer_from_json(fields.steer)
	if value_4 == nil and M.is_not_null(fields.steer) then return nil end
	return { detailedExplanation = value_1, errorType = value_2, reviewTarget = value_3, steer = value_4 }
end

function M.json_from_TurnError(value)
	--: is(value, TurnError)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.additionalDetails
	if value_1 ~= nil then fields.additionalDetails = M.json_from_text(value_1) end
	local value_2 = value.codexErrorInfo
	if value_2 ~= nil then fields.codexErrorInfo = M.json_from_any(value_2) end
	fields.message = M.json_from_text(value.message)
	local value_4 = value.misalignment
	if value_4 ~= nil then fields.misalignment = M.json_from_MisalignmentErrorDetails(value_4) end
	return { discriminator = "object", fields = fields }
end
function M.TurnError_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(TurnError))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.additionalDetails)
	if value_1 == nil and M.is_not_null(fields.additionalDetails) then return nil end
	local value_2 = M.any_from_json(fields.codexErrorInfo)
	if value_2 == nil and M.is_not_null(fields.codexErrorInfo) then return nil end
	local value_3 = M.text_from_json(fields.message)
	if value_3 == nil then return nil end
	local value_4 = M.MisalignmentErrorDetails_from_json(fields.misalignment)
	if value_4 == nil and M.is_not_null(fields.misalignment) then return nil end
	return { additionalDetails = value_1, codexErrorInfo = value_2, message = value_3, misalignment = value_4 }
end

function M.json_from_List_of_any(value)
	--: is(value, List(Json))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_any(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_any_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Json)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Json))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.any_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Turn(value)
	--: is(value, Turn)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.completedAt
	if value_1 ~= nil then fields.completedAt = M.json_from_number(value_1) end
	local value_2 = value.durationMs
	if value_2 ~= nil then fields.durationMs = M.json_from_number(value_2) end
	local value_3 = value.error
	if value_3 ~= nil then fields.error = M.json_from_TurnError(value_3) end
	fields.id = M.json_from_text(value.id)
	fields.items = M.json_from_List_of_any(value.items)
	local value_6 = value.itemsView
	if value_6 ~= nil then fields.itemsView = M.json_from_any(value_6) end
	local value_7 = value.rootTurnId
	if value_7 ~= nil then fields.rootTurnId = M.json_from_text(value_7) end
	local value_8 = value.startedAt
	if value_8 ~= nil then fields.startedAt = M.json_from_number(value_8) end
	fields.status = M.json_from_text(value.status)
	return { discriminator = "object", fields = fields }
end
function M.Turn_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Turn))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.completedAt)
	if value_1 == nil and M.is_not_null(fields.completedAt) then return nil end
	local value_2 = M.number_from_json(fields.durationMs)
	if value_2 == nil and M.is_not_null(fields.durationMs) then return nil end
	local value_3 = M.TurnError_from_json(fields.error)
	if value_3 == nil and M.is_not_null(fields.error) then return nil end
	local value_4 = M.text_from_json(fields.id)
	if value_4 == nil then return nil end
	local value_5 = M.List_of_any_from_json(fields.items)
	if value_5 == nil then return nil end
	local value_6 = M.any_from_json(fields.itemsView)
	if value_6 == nil and M.is_not_null(fields.itemsView) then return nil end
	local value_7 = M.text_from_json(fields.rootTurnId)
	if value_7 == nil and M.is_not_null(fields.rootTurnId) then return nil end
	local value_8 = M.number_from_json(fields.startedAt)
	if value_8 == nil and M.is_not_null(fields.startedAt) then return nil end
	local value_9 = M.text_from_json(fields.status)
	if value_9 == nil then return nil end
	return { completedAt = value_1, durationMs = value_2, error = value_3, id = value_4, items = value_5, itemsView = value_6, rootTurnId = value_7, startedAt = value_8, status = value_9 }
end

function M.json_from_List_of_Turn(value)
	--: is(value, List(Turn))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Turn(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Turn_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Turn)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Turn))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Turn_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Thread(value)
	--: is(value, Thread)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.agentNickname
	if value_1 ~= nil then fields.agentNickname = M.json_from_text(value_1) end
	local value_2 = value.agentRole
	if value_2 ~= nil then fields.agentRole = M.json_from_text(value_2) end
	fields.cliVersion = M.json_from_text(value.cliVersion)
	fields.createdAt = M.json_from_number(value.createdAt)
	fields.cwd = M.json_from_text(value.cwd)
	fields.ephemeral = M.json_from_boolean(value.ephemeral)
	local value_7 = value.forkedFromId
	if value_7 ~= nil then fields.forkedFromId = M.json_from_text(value_7) end
	local value_8 = value.gitInfo
	if value_8 ~= nil then fields.gitInfo = M.json_from_GitInfo(value_8) end
	local value_9 = value.historyMode
	if value_9 ~= nil then fields.historyMode = M.json_from_text(value_9) end
	fields.id = M.json_from_text(value.id)
	local value_11 = value.model
	if value_11 ~= nil then fields.model = M.json_from_text(value_11) end
	fields.modelProvider = M.json_from_text(value.modelProvider)
	local value_13 = value.name
	if value_13 ~= nil then fields.name = M.json_from_text(value_13) end
	local value_14 = value.originator
	if value_14 ~= nil then fields.originator = M.json_from_text(value_14) end
	local value_15 = value.parentThreadId
	if value_15 ~= nil then fields.parentThreadId = M.json_from_text(value_15) end
	local value_16 = value.path
	if value_16 ~= nil then fields.path = M.json_from_text(value_16) end
	fields.preview = M.json_from_text(value.preview)
	local value_18 = value.projectId
	if value_18 ~= nil then fields.projectId = M.json_from_text(value_18) end
	local value_19 = value.reasoningEffort
	if value_19 ~= nil then fields.reasoningEffort = M.json_from_text(value_19) end
	local value_20 = value.recencyAt
	if value_20 ~= nil then fields.recencyAt = M.json_from_number(value_20) end
	local value_21 = value.section
	if value_21 ~= nil then fields.section = M.json_from_ThreadSection(value_21) end
	local value_22 = value.sectionEnteredAt
	if value_22 ~= nil then fields.sectionEnteredAt = M.json_from_number(value_22) end
	fields.sessionId = M.json_from_text(value.sessionId)
	fields.source = M.json_from_any(value.source)
	fields.status = M.json_from_any(value.status)
	local value_26 = value.threadSource
	if value_26 ~= nil then fields.threadSource = M.json_from_text(value_26) end
	fields.turns = M.json_from_List_of_Turn(value.turns)
	fields.updatedAt = M.json_from_number(value.updatedAt)
	return { discriminator = "object", fields = fields }
end
function M.Thread_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Thread))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.agentNickname)
	if value_1 == nil and M.is_not_null(fields.agentNickname) then return nil end
	local value_2 = M.text_from_json(fields.agentRole)
	if value_2 == nil and M.is_not_null(fields.agentRole) then return nil end
	local value_3 = M.text_from_json(fields.cliVersion)
	if value_3 == nil then return nil end
	local value_4 = M.number_from_json(fields.createdAt)
	if value_4 == nil then return nil end
	local value_5 = M.text_from_json(fields.cwd)
	if value_5 == nil then return nil end
	local value_6 = M.boolean_from_json(fields.ephemeral)
	if value_6 == nil then return nil end
	local value_7 = M.text_from_json(fields.forkedFromId)
	if value_7 == nil and M.is_not_null(fields.forkedFromId) then return nil end
	local value_8 = M.GitInfo_from_json(fields.gitInfo)
	if value_8 == nil and M.is_not_null(fields.gitInfo) then return nil end
	local value_9 = M.text_from_json(fields.historyMode)
	if value_9 == nil and M.is_not_null(fields.historyMode) then return nil end
	local value_10 = M.text_from_json(fields.id)
	if value_10 == nil then return nil end
	local value_11 = M.text_from_json(fields.model)
	if value_11 == nil and M.is_not_null(fields.model) then return nil end
	local value_12 = M.text_from_json(fields.modelProvider)
	if value_12 == nil then return nil end
	local value_13 = M.text_from_json(fields.name)
	if value_13 == nil and M.is_not_null(fields.name) then return nil end
	local value_14 = M.text_from_json(fields.originator)
	if value_14 == nil and M.is_not_null(fields.originator) then return nil end
	local value_15 = M.text_from_json(fields.parentThreadId)
	if value_15 == nil and M.is_not_null(fields.parentThreadId) then return nil end
	local value_16 = M.text_from_json(fields.path)
	if value_16 == nil and M.is_not_null(fields.path) then return nil end
	local value_17 = M.text_from_json(fields.preview)
	if value_17 == nil then return nil end
	local value_18 = M.text_from_json(fields.projectId)
	if value_18 == nil and M.is_not_null(fields.projectId) then return nil end
	local value_19 = M.text_from_json(fields.reasoningEffort)
	if value_19 == nil and M.is_not_null(fields.reasoningEffort) then return nil end
	local value_20 = M.number_from_json(fields.recencyAt)
	if value_20 == nil and M.is_not_null(fields.recencyAt) then return nil end
	local value_21 = M.ThreadSection_from_json(fields.section)
	if value_21 == nil and M.is_not_null(fields.section) then return nil end
	local value_22 = M.number_from_json(fields.sectionEnteredAt)
	if value_22 == nil and M.is_not_null(fields.sectionEnteredAt) then return nil end
	local value_23 = M.text_from_json(fields.sessionId)
	if value_23 == nil then return nil end
	local value_24 = M.any_from_json(fields.source)
	if value_24 == nil then return nil end
	local value_25 = M.any_from_json(fields.status)
	if value_25 == nil then return nil end
	local value_26 = M.text_from_json(fields.threadSource)
	if value_26 == nil and M.is_not_null(fields.threadSource) then return nil end
	local value_27 = M.List_of_Turn_from_json(fields.turns)
	if value_27 == nil then return nil end
	local value_28 = M.number_from_json(fields.updatedAt)
	if value_28 == nil then return nil end
	return { agentNickname = value_1, agentRole = value_2, cliVersion = value_3, createdAt = value_4, cwd = value_5, ephemeral = value_6, forkedFromId = value_7, gitInfo = value_8, historyMode = value_9, id = value_10, model = value_11, modelProvider = value_12, name = value_13, originator = value_14, parentThreadId = value_15, path = value_16, preview = value_17, projectId = value_18, reasoningEffort = value_19, recencyAt = value_20, section = value_21, sectionEnteredAt = value_22, sessionId = value_23, source = value_24, status = value_25, threadSource = value_26, turns = value_27, updatedAt = value_28 }
end

function M.json_from_Thread_start_result(value)
	--: is(value, Thread_start_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.approvalPolicy = M.json_from_any(value.approvalPolicy)
	fields.approvalsReviewer = M.json_from_text(value.approvalsReviewer)
	fields.cwd = M.json_from_text(value.cwd)
	local value_4 = value.disabledPluginIds
	if value_4 ~= nil then fields.disabledPluginIds = M.json_from_List_of_text(value_4) end
	local value_5 = value.instructionSources
	if value_5 ~= nil then fields.instructionSources = M.json_from_List_of_text(value_5) end
	fields.model = M.json_from_text(value.model)
	fields.modelProvider = M.json_from_text(value.modelProvider)
	local value_8 = value.reasoningEffort
	if value_8 ~= nil then fields.reasoningEffort = M.json_from_text(value_8) end
	fields.sandbox = M.json_from_any(value.sandbox)
	local value_10 = value.serviceTier
	if value_10 ~= nil then fields.serviceTier = M.json_from_text(value_10) end
	fields.thread = M.json_from_Thread(value.thread)
	return { discriminator = "object", fields = fields }
end
function M.Thread_start_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Thread_start_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.any_from_json(fields.approvalPolicy)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.approvalsReviewer)
	if value_2 == nil then return nil end
	local value_3 = M.text_from_json(fields.cwd)
	if value_3 == nil then return nil end
	local value_4 = M.List_of_text_from_json(fields.disabledPluginIds)
	if value_4 == nil and M.is_not_null(fields.disabledPluginIds) then return nil end
	local value_5 = M.List_of_text_from_json(fields.instructionSources)
	if value_5 == nil and M.is_not_null(fields.instructionSources) then return nil end
	local value_6 = M.text_from_json(fields.model)
	if value_6 == nil then return nil end
	local value_7 = M.text_from_json(fields.modelProvider)
	if value_7 == nil then return nil end
	local value_8 = M.text_from_json(fields.reasoningEffort)
	if value_8 == nil and M.is_not_null(fields.reasoningEffort) then return nil end
	local value_9 = M.any_from_json(fields.sandbox)
	if value_9 == nil then return nil end
	local value_10 = M.text_from_json(fields.serviceTier)
	if value_10 == nil and M.is_not_null(fields.serviceTier) then return nil end
	local value_11 = M.Thread_from_json(fields.thread)
	if value_11 == nil then return nil end
	return { approvalPolicy = value_1, approvalsReviewer = value_2, cwd = value_3, disabledPluginIds = value_4, instructionSources = value_5, model = value_6, modelProvider = value_7, reasoningEffort = value_8, sandbox = value_9, serviceTier = value_10, thread = value_11 }
end

function M.json_from_Settings(value)
	--: is(value, Settings)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.developer_instructions
	if value_1 ~= nil then fields.developer_instructions = M.json_from_text(value_1) end
	fields.model = M.json_from_text(value.model)
	local value_3 = value.reasoning_effort
	if value_3 ~= nil then fields.reasoning_effort = M.json_from_text(value_3) end
	return { discriminator = "object", fields = fields }
end
function M.Settings_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Settings))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.developer_instructions)
	if value_1 == nil and M.is_not_null(fields.developer_instructions) then return nil end
	local value_2 = M.text_from_json(fields.model)
	if value_2 == nil then return nil end
	local value_3 = M.text_from_json(fields.reasoning_effort)
	if value_3 == nil and M.is_not_null(fields.reasoning_effort) then return nil end
	return { developer_instructions = value_1, model = value_2, reasoning_effort = value_3 }
end

function M.json_from_CollaborationMode(value)
	--: is(value, CollaborationMode)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.mode = M.json_from_text(value.mode)
	fields.settings = M.json_from_Settings(value.settings)
	return { discriminator = "object", fields = fields }
end
function M.CollaborationMode_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(CollaborationMode))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.mode)
	if value_1 == nil then return nil end
	local value_2 = M.Settings_from_json(fields.settings)
	if value_2 == nil then return nil end
	return { mode = value_1, settings = value_2 }
end

function M.json_from_Thread_resume_result(value)
	--: is(value, Thread_resume_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.approvalPolicy = M.json_from_any(value.approvalPolicy)
	fields.approvalsReviewer = M.json_from_text(value.approvalsReviewer)
	local value_3 = value.collaborationMode
	if value_3 ~= nil then fields.collaborationMode = M.json_from_CollaborationMode(value_3) end
	fields.cwd = M.json_from_text(value.cwd)
	local value_5 = value.disabledPluginIds
	if value_5 ~= nil then fields.disabledPluginIds = M.json_from_List_of_text(value_5) end
	local value_6 = value.instructionSources
	if value_6 ~= nil then fields.instructionSources = M.json_from_List_of_text(value_6) end
	local value_7 = value.itemsBackwardsCursor
	if value_7 ~= nil then fields.itemsBackwardsCursor = M.json_from_text(value_7) end
	fields.model = M.json_from_text(value.model)
	fields.modelProvider = M.json_from_text(value.modelProvider)
	local value_10 = value.reasoningEffort
	if value_10 ~= nil then fields.reasoningEffort = M.json_from_text(value_10) end
	fields.sandbox = M.json_from_any(value.sandbox)
	local value_12 = value.serviceTier
	if value_12 ~= nil then fields.serviceTier = M.json_from_text(value_12) end
	fields.thread = M.json_from_Thread(value.thread)
	local value_14 = value.turnsBackwardsCursor
	if value_14 ~= nil then fields.turnsBackwardsCursor = M.json_from_text(value_14) end
	return { discriminator = "object", fields = fields }
end
function M.Thread_resume_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Thread_resume_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.any_from_json(fields.approvalPolicy)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.approvalsReviewer)
	if value_2 == nil then return nil end
	local value_3 = M.CollaborationMode_from_json(fields.collaborationMode)
	if value_3 == nil and M.is_not_null(fields.collaborationMode) then return nil end
	local value_4 = M.text_from_json(fields.cwd)
	if value_4 == nil then return nil end
	local value_5 = M.List_of_text_from_json(fields.disabledPluginIds)
	if value_5 == nil and M.is_not_null(fields.disabledPluginIds) then return nil end
	local value_6 = M.List_of_text_from_json(fields.instructionSources)
	if value_6 == nil and M.is_not_null(fields.instructionSources) then return nil end
	local value_7 = M.text_from_json(fields.itemsBackwardsCursor)
	if value_7 == nil and M.is_not_null(fields.itemsBackwardsCursor) then return nil end
	local value_8 = M.text_from_json(fields.model)
	if value_8 == nil then return nil end
	local value_9 = M.text_from_json(fields.modelProvider)
	if value_9 == nil then return nil end
	local value_10 = M.text_from_json(fields.reasoningEffort)
	if value_10 == nil and M.is_not_null(fields.reasoningEffort) then return nil end
	local value_11 = M.any_from_json(fields.sandbox)
	if value_11 == nil then return nil end
	local value_12 = M.text_from_json(fields.serviceTier)
	if value_12 == nil and M.is_not_null(fields.serviceTier) then return nil end
	local value_13 = M.Thread_from_json(fields.thread)
	if value_13 == nil then return nil end
	local value_14 = M.text_from_json(fields.turnsBackwardsCursor)
	if value_14 == nil and M.is_not_null(fields.turnsBackwardsCursor) then return nil end
	return { approvalPolicy = value_1, approvalsReviewer = value_2, collaborationMode = value_3, cwd = value_4, disabledPluginIds = value_5, instructionSources = value_6, itemsBackwardsCursor = value_7, model = value_8, modelProvider = value_9, reasoningEffort = value_10, sandbox = value_11, serviceTier = value_12, thread = value_13, turnsBackwardsCursor = value_14 }
end

function M.json_from_Thread_fork_result(value)
	--: is(value, Thread_fork_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.approvalPolicy = M.json_from_any(value.approvalPolicy)
	fields.approvalsReviewer = M.json_from_text(value.approvalsReviewer)
	fields.cwd = M.json_from_text(value.cwd)
	local value_4 = value.disabledPluginIds
	if value_4 ~= nil then fields.disabledPluginIds = M.json_from_List_of_text(value_4) end
	local value_5 = value.instructionSources
	if value_5 ~= nil then fields.instructionSources = M.json_from_List_of_text(value_5) end
	fields.model = M.json_from_text(value.model)
	fields.modelProvider = M.json_from_text(value.modelProvider)
	local value_8 = value.reasoningEffort
	if value_8 ~= nil then fields.reasoningEffort = M.json_from_text(value_8) end
	fields.sandbox = M.json_from_any(value.sandbox)
	local value_10 = value.serviceTier
	if value_10 ~= nil then fields.serviceTier = M.json_from_text(value_10) end
	fields.thread = M.json_from_Thread(value.thread)
	return { discriminator = "object", fields = fields }
end
function M.Thread_fork_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Thread_fork_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.any_from_json(fields.approvalPolicy)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.approvalsReviewer)
	if value_2 == nil then return nil end
	local value_3 = M.text_from_json(fields.cwd)
	if value_3 == nil then return nil end
	local value_4 = M.List_of_text_from_json(fields.disabledPluginIds)
	if value_4 == nil and M.is_not_null(fields.disabledPluginIds) then return nil end
	local value_5 = M.List_of_text_from_json(fields.instructionSources)
	if value_5 == nil and M.is_not_null(fields.instructionSources) then return nil end
	local value_6 = M.text_from_json(fields.model)
	if value_6 == nil then return nil end
	local value_7 = M.text_from_json(fields.modelProvider)
	if value_7 == nil then return nil end
	local value_8 = M.text_from_json(fields.reasoningEffort)
	if value_8 == nil and M.is_not_null(fields.reasoningEffort) then return nil end
	local value_9 = M.any_from_json(fields.sandbox)
	if value_9 == nil then return nil end
	local value_10 = M.text_from_json(fields.serviceTier)
	if value_10 == nil and M.is_not_null(fields.serviceTier) then return nil end
	local value_11 = M.Thread_from_json(fields.thread)
	if value_11 == nil then return nil end
	return { approvalPolicy = value_1, approvalsReviewer = value_2, cwd = value_3, disabledPluginIds = value_4, instructionSources = value_5, model = value_6, modelProvider = value_7, reasoningEffort = value_8, sandbox = value_9, serviceTier = value_10, thread = value_11 }
end

function M.json_from_TurnToolOutput(value)
	--: is(value, TurnToolOutput)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.name = M.json_from_text(value.name)
	local value_2 = value.namespace
	if value_2 ~= nil then fields.namespace = M.json_from_text(value_2) end
	fields.output = M.json_from_any(value.output)
	local value_4 = value.retain
	if value_4 ~= nil then fields.retain = M.json_from_boolean(value_4) end
	return { discriminator = "object", fields = fields }
end
function M.TurnToolOutput_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(TurnToolOutput))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.name)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.namespace)
	if value_2 == nil and M.is_not_null(fields.namespace) then return nil end
	local value_3 = M.any_from_json(fields.output)
	if value_3 == nil then return nil end
	local value_4 = M.boolean_from_json(fields.retain)
	if value_4 == nil and M.is_not_null(fields.retain) then return nil end
	return { name = value_1, namespace = value_2, output = value_3, retain = value_4 }
end

function M.json_from_Turn_start_result(value)
	--: is(value, Turn_start_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.turn = M.json_from_Turn(value.turn)
	return { discriminator = "object", fields = fields }
end
function M.Turn_start_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Turn_start_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Turn_from_json(fields.turn)
	if value_1 == nil then return nil end
	return { turn = value_1 }
end

function M.json_from_Turn_steer_result(value)
	--: is(value, Turn_steer_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.turnId = M.json_from_text(value.turnId)
	return { discriminator = "object", fields = fields }
end
function M.Turn_steer_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Turn_steer_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.turnId)
	if value_1 == nil then return nil end
	return { turnId = value_1 }
end

function M.thread_start(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Thread_start_arguments)
	--: is(callback, Function({ Optional(Thread_start_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	local value_1 = arguments.approvalPolicy
	if value_1 ~= nil then argument_fields.approvalPolicy = M.json_from_any(value_1) end
	local value_2 = arguments.approvalsReviewer
	if value_2 ~= nil then argument_fields.approvalsReviewer = M.json_from_text(value_2) end
	local value_3 = arguments.baseInstructions
	if value_3 ~= nil then argument_fields.baseInstructions = M.json_from_text(value_3) end
	local value_4 = arguments.config
	if value_4 ~= nil then argument_fields.config = M.json_from_Map_of_any(value_4) end
	local value_5 = arguments.cwd
	if value_5 ~= nil then argument_fields.cwd = M.json_from_text(value_5) end
	local value_6 = arguments.developerInstructions
	if value_6 ~= nil then argument_fields.developerInstructions = M.json_from_text(value_6) end
	local value_7 = arguments.ephemeral
	if value_7 ~= nil then argument_fields.ephemeral = M.json_from_boolean(value_7) end
	local value_8 = arguments.model
	if value_8 ~= nil then argument_fields.model = M.json_from_text(value_8) end
	local value_9 = arguments.modelProvider
	if value_9 ~= nil then argument_fields.modelProvider = M.json_from_text(value_9) end
	local value_10 = arguments.personality
	if value_10 ~= nil then argument_fields.personality = M.json_from_text(value_10) end
	local value_11 = arguments.sandbox
	if value_11 ~= nil then argument_fields.sandbox = M.json_from_text(value_11) end
	local value_12 = arguments.serviceName
	if value_12 ~= nil then argument_fields.serviceName = M.json_from_text(value_12) end
	local value_13 = arguments.serviceTier
	if value_13 ~= nil then argument_fields.serviceTier = M.json_from_text(value_13) end
	local value_14 = arguments.sessionStartSource
	if value_14 ~= nil then argument_fields.sessionStartSource = M.json_from_text(value_14) end
	local value_15 = arguments.threadSource
	if value_15 ~= nil then argument_fields.threadSource = M.json_from_text(value_15) end
	return connection.call("thread/start", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Thread_start_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.thread_resume(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Thread_resume_arguments)
	--: is(callback, Function({ Optional(Thread_resume_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	local value_1 = arguments.approvalPolicy
	if value_1 ~= nil then argument_fields.approvalPolicy = M.json_from_any(value_1) end
	local value_2 = arguments.approvalsReviewer
	if value_2 ~= nil then argument_fields.approvalsReviewer = M.json_from_text(value_2) end
	local value_3 = arguments.baseInstructions
	if value_3 ~= nil then argument_fields.baseInstructions = M.json_from_text(value_3) end
	local value_4 = arguments.config
	if value_4 ~= nil then argument_fields.config = M.json_from_Map_of_any(value_4) end
	local value_5 = arguments.cwd
	if value_5 ~= nil then argument_fields.cwd = M.json_from_text(value_5) end
	local value_6 = arguments.developerInstructions
	if value_6 ~= nil then argument_fields.developerInstructions = M.json_from_text(value_6) end
	local value_7 = arguments.excludeTurns
	if value_7 ~= nil then argument_fields.excludeTurns = M.json_from_boolean(value_7) end
	local value_8 = arguments.model
	if value_8 ~= nil then argument_fields.model = M.json_from_text(value_8) end
	local value_9 = arguments.modelProvider
	if value_9 ~= nil then argument_fields.modelProvider = M.json_from_text(value_9) end
	local value_10 = arguments.personality
	if value_10 ~= nil then argument_fields.personality = M.json_from_text(value_10) end
	local value_11 = arguments.sandbox
	if value_11 ~= nil then argument_fields.sandbox = M.json_from_text(value_11) end
	local value_12 = arguments.serviceTier
	if value_12 ~= nil then argument_fields.serviceTier = M.json_from_text(value_12) end
	argument_fields.threadId = M.json_from_text(arguments.threadId)
	return connection.call("thread/resume", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Thread_resume_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.thread_fork(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Thread_fork_arguments)
	--: is(callback, Function({ Optional(Thread_fork_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	local value_1 = arguments.approvalPolicy
	if value_1 ~= nil then argument_fields.approvalPolicy = M.json_from_any(value_1) end
	local value_2 = arguments.approvalsReviewer
	if value_2 ~= nil then argument_fields.approvalsReviewer = M.json_from_text(value_2) end
	local value_3 = arguments.baseInstructions
	if value_3 ~= nil then argument_fields.baseInstructions = M.json_from_text(value_3) end
	local value_4 = arguments.config
	if value_4 ~= nil then argument_fields.config = M.json_from_Map_of_any(value_4) end
	local value_5 = arguments.cwd
	if value_5 ~= nil then argument_fields.cwd = M.json_from_text(value_5) end
	local value_6 = arguments.developerInstructions
	if value_6 ~= nil then argument_fields.developerInstructions = M.json_from_text(value_6) end
	local value_7 = arguments.ephemeral
	if value_7 ~= nil then argument_fields.ephemeral = M.json_from_boolean(value_7) end
	local value_8 = arguments.excludeTurns
	if value_8 ~= nil then argument_fields.excludeTurns = M.json_from_boolean(value_8) end
	local value_9 = arguments.lastTurnId
	if value_9 ~= nil then argument_fields.lastTurnId = M.json_from_text(value_9) end
	local value_10 = arguments.model
	if value_10 ~= nil then argument_fields.model = M.json_from_text(value_10) end
	local value_11 = arguments.modelProvider
	if value_11 ~= nil then argument_fields.modelProvider = M.json_from_text(value_11) end
	local value_12 = arguments.sandbox
	if value_12 ~= nil then argument_fields.sandbox = M.json_from_text(value_12) end
	local value_13 = arguments.serviceTier
	if value_13 ~= nil then argument_fields.serviceTier = M.json_from_text(value_13) end
	argument_fields.threadId = M.json_from_text(arguments.threadId)
	local value_15 = arguments.threadSource
	if value_15 ~= nil then argument_fields.threadSource = M.json_from_text(value_15) end
	return connection.call("thread/fork", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Thread_fork_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.turn_start(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Turn_start_arguments)
	--: is(callback, Function({ Optional(Turn_start_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	local value_1 = arguments.approvalPolicy
	if value_1 ~= nil then argument_fields.approvalPolicy = M.json_from_any(value_1) end
	local value_2 = arguments.approvalsReviewer
	if value_2 ~= nil then argument_fields.approvalsReviewer = M.json_from_text(value_2) end
	local value_3 = arguments.clientUserMessageId
	if value_3 ~= nil then argument_fields.clientUserMessageId = M.json_from_text(value_3) end
	local value_4 = arguments.cwd
	if value_4 ~= nil then argument_fields.cwd = M.json_from_text(value_4) end
	local value_5 = arguments.disabledPluginIds
	if value_5 ~= nil then argument_fields.disabledPluginIds = M.json_from_List_of_text(value_5) end
	local value_6 = arguments.effort
	if value_6 ~= nil then argument_fields.effort = M.json_from_text(value_6) end
	argument_fields.input = M.json_from_List_of_any(arguments.input)
	local value_8 = arguments.model
	if value_8 ~= nil then argument_fields.model = M.json_from_text(value_8) end
	local value_9 = arguments.outputSchema
	if value_9 ~= nil then argument_fields.outputSchema = M.json_from_any(value_9) end
	local value_10 = arguments.parentTurnId
	if value_10 ~= nil then argument_fields.parentTurnId = M.json_from_text(value_10) end
	local value_11 = arguments.personality
	if value_11 ~= nil then argument_fields.personality = M.json_from_text(value_11) end
	local value_12 = arguments.rootTurnId
	if value_12 ~= nil then argument_fields.rootTurnId = M.json_from_text(value_12) end
	local value_13 = arguments.sandboxPolicy
	if value_13 ~= nil then argument_fields.sandboxPolicy = M.json_from_any(value_13) end
	local value_14 = arguments.serviceTier
	if value_14 ~= nil then argument_fields.serviceTier = M.json_from_text(value_14) end
	local value_15 = arguments.serviceTierForTurn
	if value_15 ~= nil then argument_fields.serviceTierForTurn = M.json_from_text(value_15) end
	local value_16 = arguments.summary
	if value_16 ~= nil then argument_fields.summary = M.json_from_any(value_16) end
	argument_fields.threadId = M.json_from_text(arguments.threadId)
	local value_18 = arguments.toolOutput
	if value_18 ~= nil then argument_fields.toolOutput = M.json_from_TurnToolOutput(value_18) end
	local value_19 = arguments.turnTrigger
	if value_19 ~= nil then argument_fields.turnTrigger = M.json_from_text(value_19) end
	return connection.call("turn/start", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Turn_start_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.turn_steer(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Turn_steer_arguments)
	--: is(callback, Function({ Optional(Turn_steer_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	local value_1 = arguments.clientUserMessageId
	if value_1 ~= nil then argument_fields.clientUserMessageId = M.json_from_text(value_1) end
	argument_fields.expectedTurnId = M.json_from_text(arguments.expectedTurnId)
	argument_fields.input = M.json_from_List_of_any(arguments.input)
	argument_fields.threadId = M.json_from_text(arguments.threadId)
	return connection.call("turn/steer", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Turn_steer_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.turn_interrupt(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Turn_interrupt_arguments)
	--: is(callback, Function({ Optional(Map(String, Json)), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.threadId = M.json_from_text(arguments.threadId)
	argument_fields.turnId = M.json_from_text(arguments.turnId)
	return connection.call("turn/interrupt", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Map_of_any_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

return M
