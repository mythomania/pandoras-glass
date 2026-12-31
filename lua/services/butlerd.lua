-- From butlerd.json. Made by lua/net/from_specifications/generate_module.lua: don't change it here.
local json = require("web.json")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Meta_Authenticate_arguments = { secret = String }
--: Meta_Authenticate_result = { ok = Optional(Boolean) }
--: CavesFilters = { classification = Optional(String), gameId = Optional(Number), installLocationId = Optional(String), neverPlayed = Optional(Boolean) }
--: Fetch_Caves_arguments = { limit = Optional(Number), search = Optional(String), sortBy = Optional(String), filters = Optional(CavesFilters), reverse = Optional(Boolean), cursor = Optional(String), profileId = Optional(Number) }
--: GameEmbedData = { gameId = Optional(Number), width = Optional(Number), height = Optional(Number), fullscreen = Optional(Boolean) }
--: Platforms = { windows = Optional(String), linux = Optional(String), osx = Optional(String) }
--: User = { id = Optional(Number), username = Optional(String), displayName = Optional(String), developer = Optional(Boolean), pressUser = Optional(Boolean), url = Optional(String), coverUrl = Optional(String), stillCoverUrl = Optional(String) }
--: Sale = { id = Optional(Number), gameId = Optional(Number), rate = Optional(Number), startDate = Optional(String), endDate = Optional(String) }
--: Game = { id = Optional(Number), url = Optional(String), title = Optional(String), shortText = Optional(String), type = Optional(String), classification = Optional(String), embed = Optional(GameEmbedData), coverUrl = Optional(String), stillCoverUrl = Optional(String), createdAt = Optional(String), publishedAt = Optional(String), minPrice = Optional(Number), canBeBought = Optional(Boolean), hasDemo = Optional(Boolean), inPressSystem = Optional(Boolean), platforms = Optional(Platforms), scannedPlatforms = Optional(List(String)), user = Optional(User), userId = Optional(Number), sale = Optional(Sale), viewsCount = Optional(Number), downloadsCount = Optional(Number), purchasesCount = Optional(Number), published = Optional(Boolean) }
--: BuildFile = { id = Optional(Number), size = Optional(Number), state = Optional(String), type = Optional(String), subType = Optional(String), createdAt = Optional(String), updatedAt = Optional(String) }
--: Build = { id = Optional(Number), parentBuildId = Optional(Number), state = Optional(String), uploadId = Optional(Number), gameId = Optional(Number), userId = Optional(Number), version = Optional(Number), userVersion = Optional(String), files = Optional(List(BuildFile)), user = Optional(User), upload = Optional(Upload), game = Optional(Game), createdAt = Optional(String), updatedAt = Optional(String) }
--: Upload = { id = Optional(Number), storage = Optional(String), host = Optional(String), filename = Optional(String), displayName = Optional(String), size = Optional(Number), channelName = Optional(String), build = Optional(Build), buildId = Optional(Number), type = Optional(String), preorder = Optional(Boolean), demo = Optional(Boolean), platforms = Optional(Platforms), launchTargets = Optional(Json), launchTargetsSource = Optional(String), launchTargetsScannerVersion = Optional(String), launchTargetsExtractedSize = Optional(Number), createdAt = Optional(String), updatedAt = Optional(String) }
--: CaveStats = { installedAt = Optional(String), lastTouchedAt = Optional(String), secondsRun = Optional(Number), localSecondsRun = Optional(Number), localLastRunAt = Optional(String) }
--: CaveInstallInfo = { installedSize = Optional(Number), installLocation = Optional(String), installFolder = Optional(String), pinned = Optional(Boolean) }
--: UserGameInteraction = { userId = Optional(Number), gameId = Optional(Number), secondsRun = Optional(Number), lastRunAt = Optional(String), syncedAt = Optional(String) }
--: Cave = { id = Optional(String), game = Optional(Game), upload = Optional(Upload), build = Optional(Build), stats = Optional(CaveStats), installInfo = Optional(CaveInstallInfo), interaction = Optional(UserGameInteraction) }
--: Fetch_Caves_result = { items = Optional(List(Cave)), nextCursor = Optional(String) }
--: Fetch_Cave_arguments = { caveId = String, profileId = Optional(Number) }
--: Fetch_Cave_result = { cave = Optional(Cave), windowsPrefixPath = Optional(String) }
--: Uninstall_Perform_arguments = { caveId = String, hard = Optional(Boolean) }
--: Install_Locations_Add_arguments = { id = Optional(String), path = String }
--: InstallLocationSizeInfo = { installedSize = Optional(Number), freeSize = Optional(Number), totalSize = Optional(Number) }
--: InstallLocationSummary = { id = Optional(String), path = Optional(String), sizeInfo = Optional(InstallLocationSizeInfo) }
--: Install_Locations_Add_result = { installLocation = Optional(InstallLocationSummary) }
--: Install_Locations_Scan_arguments = { legacyMarketPath = Optional(String) }
--: Install_Locations_Scan_result = { numFoundItems = Optional(Number), numImportedItems = Optional(Number) }
--: SandboxOptions = { type = Optional(String), noNetwork = Optional(Boolean), allowEnv = Optional(List(String)) }
--: LaunchDefaults = { sandbox = Optional(Boolean), sandboxType = Optional(String), sandboxNoNetwork = Optional(Boolean), sandboxAllowEnv = Optional(List(String)) }
--: Launch_arguments = { caveId = String, prereqsDir = Optional(String), forcePrereqs = Optional(Boolean), sandbox = Optional(Boolean), sandboxOptions = Optional(SandboxOptions), commandTemplate = Optional(String), target = Optional(String), compatibilityLayer = Optional(String), profileId = Optional(Number), allowedStrategies = Optional(List(String)), defaults = Optional(LaunchDefaults) }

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

function M.json_from_Meta_Authenticate_result(value)
	--: is(value, Meta_Authenticate_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.ok
	if value_1 ~= nil then fields.ok = M.json_from_boolean(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.Meta_Authenticate_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Meta_Authenticate_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.boolean_from_json(fields.ok)
	if value_1 == nil and M.is_not_null(fields.ok) then return nil end
	return { ok = value_1 }
end

function M.json_from_CavesFilters(value)
	--: is(value, CavesFilters)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.classification
	if value_1 ~= nil then fields.classification = M.json_from_text(value_1) end
	local value_2 = value.gameId
	if value_2 ~= nil then fields.gameId = M.json_from_number(value_2) end
	local value_3 = value.installLocationId
	if value_3 ~= nil then fields.installLocationId = M.json_from_text(value_3) end
	local value_4 = value.neverPlayed
	if value_4 ~= nil then fields.neverPlayed = M.json_from_boolean(value_4) end
	return { discriminator = "object", fields = fields }
end
function M.CavesFilters_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(CavesFilters))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.classification)
	if value_1 == nil and M.is_not_null(fields.classification) then return nil end
	local value_2 = M.number_from_json(fields.gameId)
	if value_2 == nil and M.is_not_null(fields.gameId) then return nil end
	local value_3 = M.text_from_json(fields.installLocationId)
	if value_3 == nil and M.is_not_null(fields.installLocationId) then return nil end
	local value_4 = M.boolean_from_json(fields.neverPlayed)
	if value_4 == nil and M.is_not_null(fields.neverPlayed) then return nil end
	return { classification = value_1, gameId = value_2, installLocationId = value_3, neverPlayed = value_4 }
end

function M.json_from_GameEmbedData(value)
	--: is(value, GameEmbedData)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.gameId
	if value_1 ~= nil then fields.gameId = M.json_from_number(value_1) end
	local value_2 = value.width
	if value_2 ~= nil then fields.width = M.json_from_number(value_2) end
	local value_3 = value.height
	if value_3 ~= nil then fields.height = M.json_from_number(value_3) end
	local value_4 = value.fullscreen
	if value_4 ~= nil then fields.fullscreen = M.json_from_boolean(value_4) end
	return { discriminator = "object", fields = fields }
end
function M.GameEmbedData_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GameEmbedData))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.gameId)
	if value_1 == nil and M.is_not_null(fields.gameId) then return nil end
	local value_2 = M.number_from_json(fields.width)
	if value_2 == nil and M.is_not_null(fields.width) then return nil end
	local value_3 = M.number_from_json(fields.height)
	if value_3 == nil and M.is_not_null(fields.height) then return nil end
	local value_4 = M.boolean_from_json(fields.fullscreen)
	if value_4 == nil and M.is_not_null(fields.fullscreen) then return nil end
	return { gameId = value_1, width = value_2, height = value_3, fullscreen = value_4 }
end

function M.json_from_Platforms(value)
	--: is(value, Platforms)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.windows
	if value_1 ~= nil then fields.windows = M.json_from_text(value_1) end
	local value_2 = value.linux
	if value_2 ~= nil then fields.linux = M.json_from_text(value_2) end
	local value_3 = value.osx
	if value_3 ~= nil then fields.osx = M.json_from_text(value_3) end
	return { discriminator = "object", fields = fields }
end
function M.Platforms_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Platforms))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.windows)
	if value_1 == nil and M.is_not_null(fields.windows) then return nil end
	local value_2 = M.text_from_json(fields.linux)
	if value_2 == nil and M.is_not_null(fields.linux) then return nil end
	local value_3 = M.text_from_json(fields.osx)
	if value_3 == nil and M.is_not_null(fields.osx) then return nil end
	return { windows = value_1, linux = value_2, osx = value_3 }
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

function M.json_from_User(value)
	--: is(value, User)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.id
	if value_1 ~= nil then fields.id = M.json_from_number(value_1) end
	local value_2 = value.username
	if value_2 ~= nil then fields.username = M.json_from_text(value_2) end
	local value_3 = value.displayName
	if value_3 ~= nil then fields.displayName = M.json_from_text(value_3) end
	local value_4 = value.developer
	if value_4 ~= nil then fields.developer = M.json_from_boolean(value_4) end
	local value_5 = value.pressUser
	if value_5 ~= nil then fields.pressUser = M.json_from_boolean(value_5) end
	local value_6 = value.url
	if value_6 ~= nil then fields.url = M.json_from_text(value_6) end
	local value_7 = value.coverUrl
	if value_7 ~= nil then fields.coverUrl = M.json_from_text(value_7) end
	local value_8 = value.stillCoverUrl
	if value_8 ~= nil then fields.stillCoverUrl = M.json_from_text(value_8) end
	return { discriminator = "object", fields = fields }
end
function M.User_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(User))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.id)
	if value_1 == nil and M.is_not_null(fields.id) then return nil end
	local value_2 = M.text_from_json(fields.username)
	if value_2 == nil and M.is_not_null(fields.username) then return nil end
	local value_3 = M.text_from_json(fields.displayName)
	if value_3 == nil and M.is_not_null(fields.displayName) then return nil end
	local value_4 = M.boolean_from_json(fields.developer)
	if value_4 == nil and M.is_not_null(fields.developer) then return nil end
	local value_5 = M.boolean_from_json(fields.pressUser)
	if value_5 == nil and M.is_not_null(fields.pressUser) then return nil end
	local value_6 = M.text_from_json(fields.url)
	if value_6 == nil and M.is_not_null(fields.url) then return nil end
	local value_7 = M.text_from_json(fields.coverUrl)
	if value_7 == nil and M.is_not_null(fields.coverUrl) then return nil end
	local value_8 = M.text_from_json(fields.stillCoverUrl)
	if value_8 == nil and M.is_not_null(fields.stillCoverUrl) then return nil end
	return { id = value_1, username = value_2, displayName = value_3, developer = value_4, pressUser = value_5, url = value_6, coverUrl = value_7, stillCoverUrl = value_8 }
end

function M.json_from_Sale(value)
	--: is(value, Sale)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.id
	if value_1 ~= nil then fields.id = M.json_from_number(value_1) end
	local value_2 = value.gameId
	if value_2 ~= nil then fields.gameId = M.json_from_number(value_2) end
	local value_3 = value.rate
	if value_3 ~= nil then fields.rate = M.json_from_number(value_3) end
	local value_4 = value.startDate
	if value_4 ~= nil then fields.startDate = M.json_from_text(value_4) end
	local value_5 = value.endDate
	if value_5 ~= nil then fields.endDate = M.json_from_text(value_5) end
	return { discriminator = "object", fields = fields }
end
function M.Sale_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sale))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.id)
	if value_1 == nil and M.is_not_null(fields.id) then return nil end
	local value_2 = M.number_from_json(fields.gameId)
	if value_2 == nil and M.is_not_null(fields.gameId) then return nil end
	local value_3 = M.number_from_json(fields.rate)
	if value_3 == nil and M.is_not_null(fields.rate) then return nil end
	local value_4 = M.text_from_json(fields.startDate)
	if value_4 == nil and M.is_not_null(fields.startDate) then return nil end
	local value_5 = M.text_from_json(fields.endDate)
	if value_5 == nil and M.is_not_null(fields.endDate) then return nil end
	return { id = value_1, gameId = value_2, rate = value_3, startDate = value_4, endDate = value_5 }
end

function M.json_from_Game(value)
	--: is(value, Game)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.id
	if value_1 ~= nil then fields.id = M.json_from_number(value_1) end
	local value_2 = value.url
	if value_2 ~= nil then fields.url = M.json_from_text(value_2) end
	local value_3 = value.title
	if value_3 ~= nil then fields.title = M.json_from_text(value_3) end
	local value_4 = value.shortText
	if value_4 ~= nil then fields.shortText = M.json_from_text(value_4) end
	local value_5 = value.type
	if value_5 ~= nil then fields.type = M.json_from_text(value_5) end
	local value_6 = value.classification
	if value_6 ~= nil then fields.classification = M.json_from_text(value_6) end
	local value_7 = value.embed
	if value_7 ~= nil then fields.embed = M.json_from_GameEmbedData(value_7) end
	local value_8 = value.coverUrl
	if value_8 ~= nil then fields.coverUrl = M.json_from_text(value_8) end
	local value_9 = value.stillCoverUrl
	if value_9 ~= nil then fields.stillCoverUrl = M.json_from_text(value_9) end
	local value_10 = value.createdAt
	if value_10 ~= nil then fields.createdAt = M.json_from_text(value_10) end
	local value_11 = value.publishedAt
	if value_11 ~= nil then fields.publishedAt = M.json_from_text(value_11) end
	local value_12 = value.minPrice
	if value_12 ~= nil then fields.minPrice = M.json_from_number(value_12) end
	local value_13 = value.canBeBought
	if value_13 ~= nil then fields.canBeBought = M.json_from_boolean(value_13) end
	local value_14 = value.hasDemo
	if value_14 ~= nil then fields.hasDemo = M.json_from_boolean(value_14) end
	local value_15 = value.inPressSystem
	if value_15 ~= nil then fields.inPressSystem = M.json_from_boolean(value_15) end
	local value_16 = value.platforms
	if value_16 ~= nil then fields.platforms = M.json_from_Platforms(value_16) end
	local value_17 = value.scannedPlatforms
	if value_17 ~= nil then fields.scannedPlatforms = M.json_from_List_of_text(value_17) end
	local value_18 = value.user
	if value_18 ~= nil then fields.user = M.json_from_User(value_18) end
	local value_19 = value.userId
	if value_19 ~= nil then fields.userId = M.json_from_number(value_19) end
	local value_20 = value.sale
	if value_20 ~= nil then fields.sale = M.json_from_Sale(value_20) end
	local value_21 = value.viewsCount
	if value_21 ~= nil then fields.viewsCount = M.json_from_number(value_21) end
	local value_22 = value.downloadsCount
	if value_22 ~= nil then fields.downloadsCount = M.json_from_number(value_22) end
	local value_23 = value.purchasesCount
	if value_23 ~= nil then fields.purchasesCount = M.json_from_number(value_23) end
	local value_24 = value.published
	if value_24 ~= nil then fields.published = M.json_from_boolean(value_24) end
	return { discriminator = "object", fields = fields }
end
function M.Game_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Game))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.id)
	if value_1 == nil and M.is_not_null(fields.id) then return nil end
	local value_2 = M.text_from_json(fields.url)
	if value_2 == nil and M.is_not_null(fields.url) then return nil end
	local value_3 = M.text_from_json(fields.title)
	if value_3 == nil and M.is_not_null(fields.title) then return nil end
	local value_4 = M.text_from_json(fields.shortText)
	if value_4 == nil and M.is_not_null(fields.shortText) then return nil end
	local value_5 = M.text_from_json(fields.type)
	if value_5 == nil and M.is_not_null(fields.type) then return nil end
	local value_6 = M.text_from_json(fields.classification)
	if value_6 == nil and M.is_not_null(fields.classification) then return nil end
	local value_7 = M.GameEmbedData_from_json(fields.embed)
	if value_7 == nil and M.is_not_null(fields.embed) then return nil end
	local value_8 = M.text_from_json(fields.coverUrl)
	if value_8 == nil and M.is_not_null(fields.coverUrl) then return nil end
	local value_9 = M.text_from_json(fields.stillCoverUrl)
	if value_9 == nil and M.is_not_null(fields.stillCoverUrl) then return nil end
	local value_10 = M.text_from_json(fields.createdAt)
	if value_10 == nil and M.is_not_null(fields.createdAt) then return nil end
	local value_11 = M.text_from_json(fields.publishedAt)
	if value_11 == nil and M.is_not_null(fields.publishedAt) then return nil end
	local value_12 = M.number_from_json(fields.minPrice)
	if value_12 == nil and M.is_not_null(fields.minPrice) then return nil end
	local value_13 = M.boolean_from_json(fields.canBeBought)
	if value_13 == nil and M.is_not_null(fields.canBeBought) then return nil end
	local value_14 = M.boolean_from_json(fields.hasDemo)
	if value_14 == nil and M.is_not_null(fields.hasDemo) then return nil end
	local value_15 = M.boolean_from_json(fields.inPressSystem)
	if value_15 == nil and M.is_not_null(fields.inPressSystem) then return nil end
	local value_16 = M.Platforms_from_json(fields.platforms)
	if value_16 == nil and M.is_not_null(fields.platforms) then return nil end
	local value_17 = M.List_of_text_from_json(fields.scannedPlatforms)
	if value_17 == nil and M.is_not_null(fields.scannedPlatforms) then return nil end
	local value_18 = M.User_from_json(fields.user)
	if value_18 == nil and M.is_not_null(fields.user) then return nil end
	local value_19 = M.number_from_json(fields.userId)
	if value_19 == nil and M.is_not_null(fields.userId) then return nil end
	local value_20 = M.Sale_from_json(fields.sale)
	if value_20 == nil and M.is_not_null(fields.sale) then return nil end
	local value_21 = M.number_from_json(fields.viewsCount)
	if value_21 == nil and M.is_not_null(fields.viewsCount) then return nil end
	local value_22 = M.number_from_json(fields.downloadsCount)
	if value_22 == nil and M.is_not_null(fields.downloadsCount) then return nil end
	local value_23 = M.number_from_json(fields.purchasesCount)
	if value_23 == nil and M.is_not_null(fields.purchasesCount) then return nil end
	local value_24 = M.boolean_from_json(fields.published)
	if value_24 == nil and M.is_not_null(fields.published) then return nil end
	return { id = value_1, url = value_2, title = value_3, shortText = value_4, type = value_5, classification = value_6, embed = value_7, coverUrl = value_8, stillCoverUrl = value_9, createdAt = value_10, publishedAt = value_11, minPrice = value_12, canBeBought = value_13, hasDemo = value_14, inPressSystem = value_15, platforms = value_16, scannedPlatforms = value_17, user = value_18, userId = value_19, sale = value_20, viewsCount = value_21, downloadsCount = value_22, purchasesCount = value_23, published = value_24 }
end

function M.json_from_BuildFile(value)
	--: is(value, BuildFile)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.id
	if value_1 ~= nil then fields.id = M.json_from_number(value_1) end
	local value_2 = value.size
	if value_2 ~= nil then fields.size = M.json_from_number(value_2) end
	local value_3 = value.state
	if value_3 ~= nil then fields.state = M.json_from_text(value_3) end
	local value_4 = value.type
	if value_4 ~= nil then fields.type = M.json_from_text(value_4) end
	local value_5 = value.subType
	if value_5 ~= nil then fields.subType = M.json_from_text(value_5) end
	local value_6 = value.createdAt
	if value_6 ~= nil then fields.createdAt = M.json_from_text(value_6) end
	local value_7 = value.updatedAt
	if value_7 ~= nil then fields.updatedAt = M.json_from_text(value_7) end
	return { discriminator = "object", fields = fields }
end
function M.BuildFile_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(BuildFile))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.id)
	if value_1 == nil and M.is_not_null(fields.id) then return nil end
	local value_2 = M.number_from_json(fields.size)
	if value_2 == nil and M.is_not_null(fields.size) then return nil end
	local value_3 = M.text_from_json(fields.state)
	if value_3 == nil and M.is_not_null(fields.state) then return nil end
	local value_4 = M.text_from_json(fields.type)
	if value_4 == nil and M.is_not_null(fields.type) then return nil end
	local value_5 = M.text_from_json(fields.subType)
	if value_5 == nil and M.is_not_null(fields.subType) then return nil end
	local value_6 = M.text_from_json(fields.createdAt)
	if value_6 == nil and M.is_not_null(fields.createdAt) then return nil end
	local value_7 = M.text_from_json(fields.updatedAt)
	if value_7 == nil and M.is_not_null(fields.updatedAt) then return nil end
	return { id = value_1, size = value_2, state = value_3, type = value_4, subType = value_5, createdAt = value_6, updatedAt = value_7 }
end

function M.json_from_List_of_BuildFile(value)
	--: is(value, List(BuildFile))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_BuildFile(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_BuildFile_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(BuildFile)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(BuildFile))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.BuildFile_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Build(value)
	--: is(value, Build)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.id
	if value_1 ~= nil then fields.id = M.json_from_number(value_1) end
	local value_2 = value.parentBuildId
	if value_2 ~= nil then fields.parentBuildId = M.json_from_number(value_2) end
	local value_3 = value.state
	if value_3 ~= nil then fields.state = M.json_from_text(value_3) end
	local value_4 = value.uploadId
	if value_4 ~= nil then fields.uploadId = M.json_from_number(value_4) end
	local value_5 = value.gameId
	if value_5 ~= nil then fields.gameId = M.json_from_number(value_5) end
	local value_6 = value.userId
	if value_6 ~= nil then fields.userId = M.json_from_number(value_6) end
	local value_7 = value.version
	if value_7 ~= nil then fields.version = M.json_from_number(value_7) end
	local value_8 = value.userVersion
	if value_8 ~= nil then fields.userVersion = M.json_from_text(value_8) end
	local value_9 = value.files
	if value_9 ~= nil then fields.files = M.json_from_List_of_BuildFile(value_9) end
	local value_10 = value.user
	if value_10 ~= nil then fields.user = M.json_from_User(value_10) end
	local value_11 = value.upload
	if value_11 ~= nil then fields.upload = M.json_from_Upload(value_11) end
	local value_12 = value.game
	if value_12 ~= nil then fields.game = M.json_from_Game(value_12) end
	local value_13 = value.createdAt
	if value_13 ~= nil then fields.createdAt = M.json_from_text(value_13) end
	local value_14 = value.updatedAt
	if value_14 ~= nil then fields.updatedAt = M.json_from_text(value_14) end
	return { discriminator = "object", fields = fields }
end
function M.Build_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Build))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.id)
	if value_1 == nil and M.is_not_null(fields.id) then return nil end
	local value_2 = M.number_from_json(fields.parentBuildId)
	if value_2 == nil and M.is_not_null(fields.parentBuildId) then return nil end
	local value_3 = M.text_from_json(fields.state)
	if value_3 == nil and M.is_not_null(fields.state) then return nil end
	local value_4 = M.number_from_json(fields.uploadId)
	if value_4 == nil and M.is_not_null(fields.uploadId) then return nil end
	local value_5 = M.number_from_json(fields.gameId)
	if value_5 == nil and M.is_not_null(fields.gameId) then return nil end
	local value_6 = M.number_from_json(fields.userId)
	if value_6 == nil and M.is_not_null(fields.userId) then return nil end
	local value_7 = M.number_from_json(fields.version)
	if value_7 == nil and M.is_not_null(fields.version) then return nil end
	local value_8 = M.text_from_json(fields.userVersion)
	if value_8 == nil and M.is_not_null(fields.userVersion) then return nil end
	local value_9 = M.List_of_BuildFile_from_json(fields.files)
	if value_9 == nil and M.is_not_null(fields.files) then return nil end
	local value_10 = M.User_from_json(fields.user)
	if value_10 == nil and M.is_not_null(fields.user) then return nil end
	local value_11 = M.Upload_from_json(fields.upload)
	if value_11 == nil and M.is_not_null(fields.upload) then return nil end
	local value_12 = M.Game_from_json(fields.game)
	if value_12 == nil and M.is_not_null(fields.game) then return nil end
	local value_13 = M.text_from_json(fields.createdAt)
	if value_13 == nil and M.is_not_null(fields.createdAt) then return nil end
	local value_14 = M.text_from_json(fields.updatedAt)
	if value_14 == nil and M.is_not_null(fields.updatedAt) then return nil end
	return { id = value_1, parentBuildId = value_2, state = value_3, uploadId = value_4, gameId = value_5, userId = value_6, version = value_7, userVersion = value_8, files = value_9, user = value_10, upload = value_11, game = value_12, createdAt = value_13, updatedAt = value_14 }
end

function M.json_from_Upload(value)
	--: is(value, Upload)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.id
	if value_1 ~= nil then fields.id = M.json_from_number(value_1) end
	local value_2 = value.storage
	if value_2 ~= nil then fields.storage = M.json_from_text(value_2) end
	local value_3 = value.host
	if value_3 ~= nil then fields.host = M.json_from_text(value_3) end
	local value_4 = value.filename
	if value_4 ~= nil then fields.filename = M.json_from_text(value_4) end
	local value_5 = value.displayName
	if value_5 ~= nil then fields.displayName = M.json_from_text(value_5) end
	local value_6 = value.size
	if value_6 ~= nil then fields.size = M.json_from_number(value_6) end
	local value_7 = value.channelName
	if value_7 ~= nil then fields.channelName = M.json_from_text(value_7) end
	local value_8 = value.build
	if value_8 ~= nil then fields.build = M.json_from_Build(value_8) end
	local value_9 = value.buildId
	if value_9 ~= nil then fields.buildId = M.json_from_number(value_9) end
	local value_10 = value.type
	if value_10 ~= nil then fields.type = M.json_from_text(value_10) end
	local value_11 = value.preorder
	if value_11 ~= nil then fields.preorder = M.json_from_boolean(value_11) end
	local value_12 = value.demo
	if value_12 ~= nil then fields.demo = M.json_from_boolean(value_12) end
	local value_13 = value.platforms
	if value_13 ~= nil then fields.platforms = M.json_from_Platforms(value_13) end
	local value_14 = value.launchTargets
	if value_14 ~= nil then fields.launchTargets = M.json_from_any(value_14) end
	local value_15 = value.launchTargetsSource
	if value_15 ~= nil then fields.launchTargetsSource = M.json_from_text(value_15) end
	local value_16 = value.launchTargetsScannerVersion
	if value_16 ~= nil then fields.launchTargetsScannerVersion = M.json_from_text(value_16) end
	local value_17 = value.launchTargetsExtractedSize
	if value_17 ~= nil then fields.launchTargetsExtractedSize = M.json_from_number(value_17) end
	local value_18 = value.createdAt
	if value_18 ~= nil then fields.createdAt = M.json_from_text(value_18) end
	local value_19 = value.updatedAt
	if value_19 ~= nil then fields.updatedAt = M.json_from_text(value_19) end
	return { discriminator = "object", fields = fields }
end
function M.Upload_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Upload))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.id)
	if value_1 == nil and M.is_not_null(fields.id) then return nil end
	local value_2 = M.text_from_json(fields.storage)
	if value_2 == nil and M.is_not_null(fields.storage) then return nil end
	local value_3 = M.text_from_json(fields.host)
	if value_3 == nil and M.is_not_null(fields.host) then return nil end
	local value_4 = M.text_from_json(fields.filename)
	if value_4 == nil and M.is_not_null(fields.filename) then return nil end
	local value_5 = M.text_from_json(fields.displayName)
	if value_5 == nil and M.is_not_null(fields.displayName) then return nil end
	local value_6 = M.number_from_json(fields.size)
	if value_6 == nil and M.is_not_null(fields.size) then return nil end
	local value_7 = M.text_from_json(fields.channelName)
	if value_7 == nil and M.is_not_null(fields.channelName) then return nil end
	local value_8 = M.Build_from_json(fields.build)
	if value_8 == nil and M.is_not_null(fields.build) then return nil end
	local value_9 = M.number_from_json(fields.buildId)
	if value_9 == nil and M.is_not_null(fields.buildId) then return nil end
	local value_10 = M.text_from_json(fields.type)
	if value_10 == nil and M.is_not_null(fields.type) then return nil end
	local value_11 = M.boolean_from_json(fields.preorder)
	if value_11 == nil and M.is_not_null(fields.preorder) then return nil end
	local value_12 = M.boolean_from_json(fields.demo)
	if value_12 == nil and M.is_not_null(fields.demo) then return nil end
	local value_13 = M.Platforms_from_json(fields.platforms)
	if value_13 == nil and M.is_not_null(fields.platforms) then return nil end
	local value_14 = M.any_from_json(fields.launchTargets)
	if value_14 == nil and M.is_not_null(fields.launchTargets) then return nil end
	local value_15 = M.text_from_json(fields.launchTargetsSource)
	if value_15 == nil and M.is_not_null(fields.launchTargetsSource) then return nil end
	local value_16 = M.text_from_json(fields.launchTargetsScannerVersion)
	if value_16 == nil and M.is_not_null(fields.launchTargetsScannerVersion) then return nil end
	local value_17 = M.number_from_json(fields.launchTargetsExtractedSize)
	if value_17 == nil and M.is_not_null(fields.launchTargetsExtractedSize) then return nil end
	local value_18 = M.text_from_json(fields.createdAt)
	if value_18 == nil and M.is_not_null(fields.createdAt) then return nil end
	local value_19 = M.text_from_json(fields.updatedAt)
	if value_19 == nil and M.is_not_null(fields.updatedAt) then return nil end
	return { id = value_1, storage = value_2, host = value_3, filename = value_4, displayName = value_5, size = value_6, channelName = value_7, build = value_8, buildId = value_9, type = value_10, preorder = value_11, demo = value_12, platforms = value_13, launchTargets = value_14, launchTargetsSource = value_15, launchTargetsScannerVersion = value_16, launchTargetsExtractedSize = value_17, createdAt = value_18, updatedAt = value_19 }
end

function M.json_from_CaveStats(value)
	--: is(value, CaveStats)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.installedAt
	if value_1 ~= nil then fields.installedAt = M.json_from_text(value_1) end
	local value_2 = value.lastTouchedAt
	if value_2 ~= nil then fields.lastTouchedAt = M.json_from_text(value_2) end
	local value_3 = value.secondsRun
	if value_3 ~= nil then fields.secondsRun = M.json_from_number(value_3) end
	local value_4 = value.localSecondsRun
	if value_4 ~= nil then fields.localSecondsRun = M.json_from_number(value_4) end
	local value_5 = value.localLastRunAt
	if value_5 ~= nil then fields.localLastRunAt = M.json_from_text(value_5) end
	return { discriminator = "object", fields = fields }
end
function M.CaveStats_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(CaveStats))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.installedAt)
	if value_1 == nil and M.is_not_null(fields.installedAt) then return nil end
	local value_2 = M.text_from_json(fields.lastTouchedAt)
	if value_2 == nil and M.is_not_null(fields.lastTouchedAt) then return nil end
	local value_3 = M.number_from_json(fields.secondsRun)
	if value_3 == nil and M.is_not_null(fields.secondsRun) then return nil end
	local value_4 = M.number_from_json(fields.localSecondsRun)
	if value_4 == nil and M.is_not_null(fields.localSecondsRun) then return nil end
	local value_5 = M.text_from_json(fields.localLastRunAt)
	if value_5 == nil and M.is_not_null(fields.localLastRunAt) then return nil end
	return { installedAt = value_1, lastTouchedAt = value_2, secondsRun = value_3, localSecondsRun = value_4, localLastRunAt = value_5 }
end

function M.json_from_CaveInstallInfo(value)
	--: is(value, CaveInstallInfo)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.installedSize
	if value_1 ~= nil then fields.installedSize = M.json_from_number(value_1) end
	local value_2 = value.installLocation
	if value_2 ~= nil then fields.installLocation = M.json_from_text(value_2) end
	local value_3 = value.installFolder
	if value_3 ~= nil then fields.installFolder = M.json_from_text(value_3) end
	local value_4 = value.pinned
	if value_4 ~= nil then fields.pinned = M.json_from_boolean(value_4) end
	return { discriminator = "object", fields = fields }
end
function M.CaveInstallInfo_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(CaveInstallInfo))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.installedSize)
	if value_1 == nil and M.is_not_null(fields.installedSize) then return nil end
	local value_2 = M.text_from_json(fields.installLocation)
	if value_2 == nil and M.is_not_null(fields.installLocation) then return nil end
	local value_3 = M.text_from_json(fields.installFolder)
	if value_3 == nil and M.is_not_null(fields.installFolder) then return nil end
	local value_4 = M.boolean_from_json(fields.pinned)
	if value_4 == nil and M.is_not_null(fields.pinned) then return nil end
	return { installedSize = value_1, installLocation = value_2, installFolder = value_3, pinned = value_4 }
end

function M.json_from_UserGameInteraction(value)
	--: is(value, UserGameInteraction)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.userId
	if value_1 ~= nil then fields.userId = M.json_from_number(value_1) end
	local value_2 = value.gameId
	if value_2 ~= nil then fields.gameId = M.json_from_number(value_2) end
	local value_3 = value.secondsRun
	if value_3 ~= nil then fields.secondsRun = M.json_from_number(value_3) end
	local value_4 = value.lastRunAt
	if value_4 ~= nil then fields.lastRunAt = M.json_from_text(value_4) end
	local value_5 = value.syncedAt
	if value_5 ~= nil then fields.syncedAt = M.json_from_text(value_5) end
	return { discriminator = "object", fields = fields }
end
function M.UserGameInteraction_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(UserGameInteraction))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.userId)
	if value_1 == nil and M.is_not_null(fields.userId) then return nil end
	local value_2 = M.number_from_json(fields.gameId)
	if value_2 == nil and M.is_not_null(fields.gameId) then return nil end
	local value_3 = M.number_from_json(fields.secondsRun)
	if value_3 == nil and M.is_not_null(fields.secondsRun) then return nil end
	local value_4 = M.text_from_json(fields.lastRunAt)
	if value_4 == nil and M.is_not_null(fields.lastRunAt) then return nil end
	local value_5 = M.text_from_json(fields.syncedAt)
	if value_5 == nil and M.is_not_null(fields.syncedAt) then return nil end
	return { userId = value_1, gameId = value_2, secondsRun = value_3, lastRunAt = value_4, syncedAt = value_5 }
end

function M.json_from_Cave(value)
	--: is(value, Cave)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.id
	if value_1 ~= nil then fields.id = M.json_from_text(value_1) end
	local value_2 = value.game
	if value_2 ~= nil then fields.game = M.json_from_Game(value_2) end
	local value_3 = value.upload
	if value_3 ~= nil then fields.upload = M.json_from_Upload(value_3) end
	local value_4 = value.build
	if value_4 ~= nil then fields.build = M.json_from_Build(value_4) end
	local value_5 = value.stats
	if value_5 ~= nil then fields.stats = M.json_from_CaveStats(value_5) end
	local value_6 = value.installInfo
	if value_6 ~= nil then fields.installInfo = M.json_from_CaveInstallInfo(value_6) end
	local value_7 = value.interaction
	if value_7 ~= nil then fields.interaction = M.json_from_UserGameInteraction(value_7) end
	return { discriminator = "object", fields = fields }
end
function M.Cave_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Cave))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.id)
	if value_1 == nil and M.is_not_null(fields.id) then return nil end
	local value_2 = M.Game_from_json(fields.game)
	if value_2 == nil and M.is_not_null(fields.game) then return nil end
	local value_3 = M.Upload_from_json(fields.upload)
	if value_3 == nil and M.is_not_null(fields.upload) then return nil end
	local value_4 = M.Build_from_json(fields.build)
	if value_4 == nil and M.is_not_null(fields.build) then return nil end
	local value_5 = M.CaveStats_from_json(fields.stats)
	if value_5 == nil and M.is_not_null(fields.stats) then return nil end
	local value_6 = M.CaveInstallInfo_from_json(fields.installInfo)
	if value_6 == nil and M.is_not_null(fields.installInfo) then return nil end
	local value_7 = M.UserGameInteraction_from_json(fields.interaction)
	if value_7 == nil and M.is_not_null(fields.interaction) then return nil end
	return { id = value_1, game = value_2, upload = value_3, build = value_4, stats = value_5, installInfo = value_6, interaction = value_7 }
end

function M.json_from_List_of_Cave(value)
	--: is(value, List(Cave))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Cave(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Cave_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Cave)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Cave))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Cave_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Fetch_Caves_result(value)
	--: is(value, Fetch_Caves_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.items
	if value_1 ~= nil then fields.items = M.json_from_List_of_Cave(value_1) end
	local value_2 = value.nextCursor
	if value_2 ~= nil then fields.nextCursor = M.json_from_text(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.Fetch_Caves_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Fetch_Caves_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_Cave_from_json(fields.items)
	if value_1 == nil and M.is_not_null(fields.items) then return nil end
	local value_2 = M.text_from_json(fields.nextCursor)
	if value_2 == nil and M.is_not_null(fields.nextCursor) then return nil end
	return { items = value_1, nextCursor = value_2 }
end

function M.json_from_Fetch_Cave_result(value)
	--: is(value, Fetch_Cave_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.cave
	if value_1 ~= nil then fields.cave = M.json_from_Cave(value_1) end
	local value_2 = value.windowsPrefixPath
	if value_2 ~= nil then fields.windowsPrefixPath = M.json_from_text(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.Fetch_Cave_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Fetch_Cave_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Cave_from_json(fields.cave)
	if value_1 == nil and M.is_not_null(fields.cave) then return nil end
	local value_2 = M.text_from_json(fields.windowsPrefixPath)
	if value_2 == nil and M.is_not_null(fields.windowsPrefixPath) then return nil end
	return { cave = value_1, windowsPrefixPath = value_2 }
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

function M.json_from_InstallLocationSizeInfo(value)
	--: is(value, InstallLocationSizeInfo)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.installedSize
	if value_1 ~= nil then fields.installedSize = M.json_from_number(value_1) end
	local value_2 = value.freeSize
	if value_2 ~= nil then fields.freeSize = M.json_from_number(value_2) end
	local value_3 = value.totalSize
	if value_3 ~= nil then fields.totalSize = M.json_from_number(value_3) end
	return { discriminator = "object", fields = fields }
end
function M.InstallLocationSizeInfo_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(InstallLocationSizeInfo))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.installedSize)
	if value_1 == nil and M.is_not_null(fields.installedSize) then return nil end
	local value_2 = M.number_from_json(fields.freeSize)
	if value_2 == nil and M.is_not_null(fields.freeSize) then return nil end
	local value_3 = M.number_from_json(fields.totalSize)
	if value_3 == nil and M.is_not_null(fields.totalSize) then return nil end
	return { installedSize = value_1, freeSize = value_2, totalSize = value_3 }
end

function M.json_from_InstallLocationSummary(value)
	--: is(value, InstallLocationSummary)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.id
	if value_1 ~= nil then fields.id = M.json_from_text(value_1) end
	local value_2 = value.path
	if value_2 ~= nil then fields.path = M.json_from_text(value_2) end
	local value_3 = value.sizeInfo
	if value_3 ~= nil then fields.sizeInfo = M.json_from_InstallLocationSizeInfo(value_3) end
	return { discriminator = "object", fields = fields }
end
function M.InstallLocationSummary_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(InstallLocationSummary))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.id)
	if value_1 == nil and M.is_not_null(fields.id) then return nil end
	local value_2 = M.text_from_json(fields.path)
	if value_2 == nil and M.is_not_null(fields.path) then return nil end
	local value_3 = M.InstallLocationSizeInfo_from_json(fields.sizeInfo)
	if value_3 == nil and M.is_not_null(fields.sizeInfo) then return nil end
	return { id = value_1, path = value_2, sizeInfo = value_3 }
end

function M.json_from_Install_Locations_Add_result(value)
	--: is(value, Install_Locations_Add_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.installLocation
	if value_1 ~= nil then fields.installLocation = M.json_from_InstallLocationSummary(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.Install_Locations_Add_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Install_Locations_Add_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.InstallLocationSummary_from_json(fields.installLocation)
	if value_1 == nil and M.is_not_null(fields.installLocation) then return nil end
	return { installLocation = value_1 }
end

function M.json_from_Install_Locations_Scan_result(value)
	--: is(value, Install_Locations_Scan_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.numFoundItems
	if value_1 ~= nil then fields.numFoundItems = M.json_from_number(value_1) end
	local value_2 = value.numImportedItems
	if value_2 ~= nil then fields.numImportedItems = M.json_from_number(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.Install_Locations_Scan_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Install_Locations_Scan_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.numFoundItems)
	if value_1 == nil and M.is_not_null(fields.numFoundItems) then return nil end
	local value_2 = M.number_from_json(fields.numImportedItems)
	if value_2 == nil and M.is_not_null(fields.numImportedItems) then return nil end
	return { numFoundItems = value_1, numImportedItems = value_2 }
end

function M.json_from_SandboxOptions(value)
	--: is(value, SandboxOptions)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.type
	if value_1 ~= nil then fields.type = M.json_from_text(value_1) end
	local value_2 = value.noNetwork
	if value_2 ~= nil then fields.noNetwork = M.json_from_boolean(value_2) end
	local value_3 = value.allowEnv
	if value_3 ~= nil then fields.allowEnv = M.json_from_List_of_text(value_3) end
	return { discriminator = "object", fields = fields }
end
function M.SandboxOptions_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(SandboxOptions))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.type)
	if value_1 == nil and M.is_not_null(fields.type) then return nil end
	local value_2 = M.boolean_from_json(fields.noNetwork)
	if value_2 == nil and M.is_not_null(fields.noNetwork) then return nil end
	local value_3 = M.List_of_text_from_json(fields.allowEnv)
	if value_3 == nil and M.is_not_null(fields.allowEnv) then return nil end
	return { type = value_1, noNetwork = value_2, allowEnv = value_3 }
end

function M.json_from_LaunchDefaults(value)
	--: is(value, LaunchDefaults)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.sandbox
	if value_1 ~= nil then fields.sandbox = M.json_from_boolean(value_1) end
	local value_2 = value.sandboxType
	if value_2 ~= nil then fields.sandboxType = M.json_from_text(value_2) end
	local value_3 = value.sandboxNoNetwork
	if value_3 ~= nil then fields.sandboxNoNetwork = M.json_from_boolean(value_3) end
	local value_4 = value.sandboxAllowEnv
	if value_4 ~= nil then fields.sandboxAllowEnv = M.json_from_List_of_text(value_4) end
	return { discriminator = "object", fields = fields }
end
function M.LaunchDefaults_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(LaunchDefaults))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.boolean_from_json(fields.sandbox)
	if value_1 == nil and M.is_not_null(fields.sandbox) then return nil end
	local value_2 = M.text_from_json(fields.sandboxType)
	if value_2 == nil and M.is_not_null(fields.sandboxType) then return nil end
	local value_3 = M.boolean_from_json(fields.sandboxNoNetwork)
	if value_3 == nil and M.is_not_null(fields.sandboxNoNetwork) then return nil end
	local value_4 = M.List_of_text_from_json(fields.sandboxAllowEnv)
	if value_4 == nil and M.is_not_null(fields.sandboxAllowEnv) then return nil end
	return { sandbox = value_1, sandboxType = value_2, sandboxNoNetwork = value_3, sandboxAllowEnv = value_4 }
end

function M.Meta_Authenticate(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Meta_Authenticate_arguments)
	--: is(callback, Function({ Optional(Meta_Authenticate_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.secret = M.json_from_text(arguments.secret)
	return connection.call("Meta.Authenticate", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Meta_Authenticate_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.Fetch_Caves(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Fetch_Caves_arguments)
	--: is(callback, Function({ Optional(Fetch_Caves_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	local value_1 = arguments.limit
	if value_1 ~= nil then argument_fields.limit = M.json_from_number(value_1) end
	local value_2 = arguments.search
	if value_2 ~= nil then argument_fields.search = M.json_from_text(value_2) end
	local value_3 = arguments.sortBy
	if value_3 ~= nil then argument_fields.sortBy = M.json_from_text(value_3) end
	local value_4 = arguments.filters
	if value_4 ~= nil then argument_fields.filters = M.json_from_CavesFilters(value_4) end
	local value_5 = arguments.reverse
	if value_5 ~= nil then argument_fields.reverse = M.json_from_boolean(value_5) end
	local value_6 = arguments.cursor
	if value_6 ~= nil then argument_fields.cursor = M.json_from_text(value_6) end
	local value_7 = arguments.profileId
	if value_7 ~= nil then argument_fields.profileId = M.json_from_number(value_7) end
	return connection.call("Fetch.Caves", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Fetch_Caves_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.Fetch_Cave(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Fetch_Cave_arguments)
	--: is(callback, Function({ Optional(Fetch_Cave_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.caveId = M.json_from_text(arguments.caveId)
	local value_2 = arguments.profileId
	if value_2 ~= nil then argument_fields.profileId = M.json_from_number(value_2) end
	return connection.call("Fetch.Cave", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Fetch_Cave_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.Uninstall_Perform(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Uninstall_Perform_arguments)
	--: is(callback, Function({ Optional(Map(String, Json)), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.caveId = M.json_from_text(arguments.caveId)
	local value_2 = arguments.hard
	if value_2 ~= nil then argument_fields.hard = M.json_from_boolean(value_2) end
	return connection.call("Uninstall.Perform", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Map_of_any_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.Install_Locations_Add(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Install_Locations_Add_arguments)
	--: is(callback, Function({ Optional(Install_Locations_Add_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	local value_1 = arguments.id
	if value_1 ~= nil then argument_fields.id = M.json_from_text(value_1) end
	argument_fields.path = M.json_from_text(arguments.path)
	return connection.call("Install.Locations.Add", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Install_Locations_Add_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.Install_Locations_Scan(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Install_Locations_Scan_arguments)
	--: is(callback, Function({ Optional(Install_Locations_Scan_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	local value_1 = arguments.legacyMarketPath
	if value_1 ~= nil then argument_fields.legacyMarketPath = M.json_from_text(value_1) end
	return connection.call("Install.Locations.Scan", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Install_Locations_Scan_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.Launch(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Launch_arguments)
	--: is(callback, Function({ Optional(Map(String, Json)), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.caveId = M.json_from_text(arguments.caveId)
	local value_2 = arguments.prereqsDir
	if value_2 ~= nil then argument_fields.prereqsDir = M.json_from_text(value_2) end
	local value_3 = arguments.forcePrereqs
	if value_3 ~= nil then argument_fields.forcePrereqs = M.json_from_boolean(value_3) end
	local value_4 = arguments.sandbox
	if value_4 ~= nil then argument_fields.sandbox = M.json_from_boolean(value_4) end
	local value_5 = arguments.sandboxOptions
	if value_5 ~= nil then argument_fields.sandboxOptions = M.json_from_SandboxOptions(value_5) end
	local value_6 = arguments.commandTemplate
	if value_6 ~= nil then argument_fields.commandTemplate = M.json_from_text(value_6) end
	local value_7 = arguments.target
	if value_7 ~= nil then argument_fields.target = M.json_from_text(value_7) end
	local value_8 = arguments.compatibilityLayer
	if value_8 ~= nil then argument_fields.compatibilityLayer = M.json_from_text(value_8) end
	local value_9 = arguments.profileId
	if value_9 ~= nil then argument_fields.profileId = M.json_from_number(value_9) end
	local value_10 = arguments.allowedStrategies
	if value_10 ~= nil then argument_fields.allowedStrategies = M.json_from_List_of_text(value_10) end
	local value_11 = arguments.defaults
	if value_11 ~= nil then argument_fields.defaults = M.json_from_LaunchDefaults(value_11) end
	return connection.call("Launch", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Map_of_any_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

return M
