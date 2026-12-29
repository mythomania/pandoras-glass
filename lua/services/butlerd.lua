-- From butlerd.json. Made by lua/net/from_specifications/module.lua: don't change it here.
local json = require("web.json")
local schema = require("net.schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Hearing = { part = Optional(Function({ Json }, {})), progress = Optional(Function({ Number, Optional(Number) }, {})) }
--: Meta_Authenticate_takes = { secret = String }
--: Meta_Authenticate_gives = { ok = Optional(Boolean) }
--: CavesFilters = { classification = Optional(String), gameId = Optional(Number), installLocationId = Optional(String), neverPlayed = Optional(Boolean) }
--: Fetch_Caves_takes = { limit = Optional(Number), search = Optional(String), sortBy = Optional(String), filters = Optional(CavesFilters), reverse = Optional(Boolean), cursor = Optional(String), profileId = Optional(Number) }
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
--: Fetch_Caves_gives = { items = Optional(List(Cave)), nextCursor = Optional(String) }
--: Fetch_Cave_takes = { caveId = String, profileId = Optional(Number) }
--: Fetch_Cave_gives = { cave = Optional(Cave), windowsPrefixPath = Optional(String) }
--: Uninstall_Perform_takes = { caveId = String, hard = Optional(Boolean) }
--: Install_Locations_Add_takes = { id = Optional(String), path = String }
--: InstallLocationSizeInfo = { installedSize = Optional(Number), freeSize = Optional(Number), totalSize = Optional(Number) }
--: InstallLocationSummary = { id = Optional(String), path = Optional(String), sizeInfo = Optional(InstallLocationSizeInfo) }
--: Install_Locations_Add_gives = { installLocation = Optional(InstallLocationSummary) }
--: Install_Locations_Scan_takes = { legacyMarketPath = Optional(String) }
--: Install_Locations_Scan_gives = { numFoundItems = Optional(Number), numImportedItems = Optional(Number) }
--: SandboxOptions = { type = Optional(String), noNetwork = Optional(Boolean), allowEnv = Optional(List(String)) }
--: LaunchDefaults = { sandbox = Optional(Boolean), sandboxType = Optional(String), sandboxNoNetwork = Optional(Boolean), sandboxAllowEnv = Optional(List(String)) }
--: Launch_takes = { caveId = String, prereqsDir = Optional(String), forcePrereqs = Optional(Boolean), sandbox = Optional(Boolean), sandboxOptions = Optional(SandboxOptions), commandTemplate = Optional(String), target = Optional(String), compatibilityLayer = Optional(String), profileId = Optional(Number), allowedStrategies = Optional(List(String)), defaults = Optional(LaunchDefaults) }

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

function M.write_Meta_Authenticate_gives(value)
	--: is(value, Meta_Authenticate_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.ok
	if v1 ~= nil then fields.ok = M.write_boolean(v1) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Meta_Authenticate_gives, { Meta_Authenticate_gives }, { Json })
function M.read_Meta_Authenticate_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_boolean(fields.ok)
	if v1 == nil and M.is_something(fields.ok) then return nil end
	return { ok = v1 }
end
--: is_function(M.read_Meta_Authenticate_gives, { Optional(Json) }, { Optional(Meta_Authenticate_gives) })

function M.write_CavesFilters(value)
	--: is(value, CavesFilters)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.classification
	if v1 ~= nil then fields.classification = M.write_text(v1) end
	local v2 = value.gameId
	if v2 ~= nil then fields.gameId = M.write_number(v2) end
	local v3 = value.installLocationId
	if v3 ~= nil then fields.installLocationId = M.write_text(v3) end
	local v4 = value.neverPlayed
	if v4 ~= nil then fields.neverPlayed = M.write_boolean(v4) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_CavesFilters, { CavesFilters }, { Json })
function M.read_CavesFilters(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.classification)
	if v1 == nil and M.is_something(fields.classification) then return nil end
	local v2 = M.read_number(fields.gameId)
	if v2 == nil and M.is_something(fields.gameId) then return nil end
	local v3 = M.read_text(fields.installLocationId)
	if v3 == nil and M.is_something(fields.installLocationId) then return nil end
	local v4 = M.read_boolean(fields.neverPlayed)
	if v4 == nil and M.is_something(fields.neverPlayed) then return nil end
	return { classification = v1, gameId = v2, installLocationId = v3, neverPlayed = v4 }
end
--: is_function(M.read_CavesFilters, { Optional(Json) }, { Optional(CavesFilters) })

function M.write_GameEmbedData(value)
	--: is(value, GameEmbedData)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.gameId
	if v1 ~= nil then fields.gameId = M.write_number(v1) end
	local v2 = value.width
	if v2 ~= nil then fields.width = M.write_number(v2) end
	local v3 = value.height
	if v3 ~= nil then fields.height = M.write_number(v3) end
	local v4 = value.fullscreen
	if v4 ~= nil then fields.fullscreen = M.write_boolean(v4) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_GameEmbedData, { GameEmbedData }, { Json })
function M.read_GameEmbedData(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.gameId)
	if v1 == nil and M.is_something(fields.gameId) then return nil end
	local v2 = M.read_number(fields.width)
	if v2 == nil and M.is_something(fields.width) then return nil end
	local v3 = M.read_number(fields.height)
	if v3 == nil and M.is_something(fields.height) then return nil end
	local v4 = M.read_boolean(fields.fullscreen)
	if v4 == nil and M.is_something(fields.fullscreen) then return nil end
	return { gameId = v1, width = v2, height = v3, fullscreen = v4 }
end
--: is_function(M.read_GameEmbedData, { Optional(Json) }, { Optional(GameEmbedData) })

function M.write_Platforms(value)
	--: is(value, Platforms)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.windows
	if v1 ~= nil then fields.windows = M.write_text(v1) end
	local v2 = value.linux
	if v2 ~= nil then fields.linux = M.write_text(v2) end
	local v3 = value.osx
	if v3 ~= nil then fields.osx = M.write_text(v3) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Platforms, { Platforms }, { Json })
function M.read_Platforms(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.windows)
	if v1 == nil and M.is_something(fields.windows) then return nil end
	local v2 = M.read_text(fields.linux)
	if v2 == nil and M.is_something(fields.linux) then return nil end
	local v3 = M.read_text(fields.osx)
	if v3 == nil and M.is_something(fields.osx) then return nil end
	return { windows = v1, linux = v2, osx = v3 }
end
--: is_function(M.read_Platforms, { Optional(Json) }, { Optional(Platforms) })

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

function M.write_User(value)
	--: is(value, User)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.id
	if v1 ~= nil then fields.id = M.write_number(v1) end
	local v2 = value.username
	if v2 ~= nil then fields.username = M.write_text(v2) end
	local v3 = value.displayName
	if v3 ~= nil then fields.displayName = M.write_text(v3) end
	local v4 = value.developer
	if v4 ~= nil then fields.developer = M.write_boolean(v4) end
	local v5 = value.pressUser
	if v5 ~= nil then fields.pressUser = M.write_boolean(v5) end
	local v6 = value.url
	if v6 ~= nil then fields.url = M.write_text(v6) end
	local v7 = value.coverUrl
	if v7 ~= nil then fields.coverUrl = M.write_text(v7) end
	local v8 = value.stillCoverUrl
	if v8 ~= nil then fields.stillCoverUrl = M.write_text(v8) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_User, { User }, { Json })
function M.read_User(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.id)
	if v1 == nil and M.is_something(fields.id) then return nil end
	local v2 = M.read_text(fields.username)
	if v2 == nil and M.is_something(fields.username) then return nil end
	local v3 = M.read_text(fields.displayName)
	if v3 == nil and M.is_something(fields.displayName) then return nil end
	local v4 = M.read_boolean(fields.developer)
	if v4 == nil and M.is_something(fields.developer) then return nil end
	local v5 = M.read_boolean(fields.pressUser)
	if v5 == nil and M.is_something(fields.pressUser) then return nil end
	local v6 = M.read_text(fields.url)
	if v6 == nil and M.is_something(fields.url) then return nil end
	local v7 = M.read_text(fields.coverUrl)
	if v7 == nil and M.is_something(fields.coverUrl) then return nil end
	local v8 = M.read_text(fields.stillCoverUrl)
	if v8 == nil and M.is_something(fields.stillCoverUrl) then return nil end
	return { id = v1, username = v2, displayName = v3, developer = v4, pressUser = v5, url = v6, coverUrl = v7, stillCoverUrl = v8 }
end
--: is_function(M.read_User, { Optional(Json) }, { Optional(User) })

function M.write_Sale(value)
	--: is(value, Sale)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.id
	if v1 ~= nil then fields.id = M.write_number(v1) end
	local v2 = value.gameId
	if v2 ~= nil then fields.gameId = M.write_number(v2) end
	local v3 = value.rate
	if v3 ~= nil then fields.rate = M.write_number(v3) end
	local v4 = value.startDate
	if v4 ~= nil then fields.startDate = M.write_text(v4) end
	local v5 = value.endDate
	if v5 ~= nil then fields.endDate = M.write_text(v5) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sale, { Sale }, { Json })
function M.read_Sale(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.id)
	if v1 == nil and M.is_something(fields.id) then return nil end
	local v2 = M.read_number(fields.gameId)
	if v2 == nil and M.is_something(fields.gameId) then return nil end
	local v3 = M.read_number(fields.rate)
	if v3 == nil and M.is_something(fields.rate) then return nil end
	local v4 = M.read_text(fields.startDate)
	if v4 == nil and M.is_something(fields.startDate) then return nil end
	local v5 = M.read_text(fields.endDate)
	if v5 == nil and M.is_something(fields.endDate) then return nil end
	return { id = v1, gameId = v2, rate = v3, startDate = v4, endDate = v5 }
end
--: is_function(M.read_Sale, { Optional(Json) }, { Optional(Sale) })

function M.write_Game(value)
	--: is(value, Game)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.id
	if v1 ~= nil then fields.id = M.write_number(v1) end
	local v2 = value.url
	if v2 ~= nil then fields.url = M.write_text(v2) end
	local v3 = value.title
	if v3 ~= nil then fields.title = M.write_text(v3) end
	local v4 = value.shortText
	if v4 ~= nil then fields.shortText = M.write_text(v4) end
	local v5 = value.type
	if v5 ~= nil then fields.type = M.write_text(v5) end
	local v6 = value.classification
	if v6 ~= nil then fields.classification = M.write_text(v6) end
	local v7 = value.embed
	if v7 ~= nil then fields.embed = M.write_GameEmbedData(v7) end
	local v8 = value.coverUrl
	if v8 ~= nil then fields.coverUrl = M.write_text(v8) end
	local v9 = value.stillCoverUrl
	if v9 ~= nil then fields.stillCoverUrl = M.write_text(v9) end
	local v10 = value.createdAt
	if v10 ~= nil then fields.createdAt = M.write_text(v10) end
	local v11 = value.publishedAt
	if v11 ~= nil then fields.publishedAt = M.write_text(v11) end
	local v12 = value.minPrice
	if v12 ~= nil then fields.minPrice = M.write_number(v12) end
	local v13 = value.canBeBought
	if v13 ~= nil then fields.canBeBought = M.write_boolean(v13) end
	local v14 = value.hasDemo
	if v14 ~= nil then fields.hasDemo = M.write_boolean(v14) end
	local v15 = value.inPressSystem
	if v15 ~= nil then fields.inPressSystem = M.write_boolean(v15) end
	local v16 = value.platforms
	if v16 ~= nil then fields.platforms = M.write_Platforms(v16) end
	local v17 = value.scannedPlatforms
	if v17 ~= nil then fields.scannedPlatforms = M.write_List_of_text(v17) end
	local v18 = value.user
	if v18 ~= nil then fields.user = M.write_User(v18) end
	local v19 = value.userId
	if v19 ~= nil then fields.userId = M.write_number(v19) end
	local v20 = value.sale
	if v20 ~= nil then fields.sale = M.write_Sale(v20) end
	local v21 = value.viewsCount
	if v21 ~= nil then fields.viewsCount = M.write_number(v21) end
	local v22 = value.downloadsCount
	if v22 ~= nil then fields.downloadsCount = M.write_number(v22) end
	local v23 = value.purchasesCount
	if v23 ~= nil then fields.purchasesCount = M.write_number(v23) end
	local v24 = value.published
	if v24 ~= nil then fields.published = M.write_boolean(v24) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Game, { Game }, { Json })
function M.read_Game(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.id)
	if v1 == nil and M.is_something(fields.id) then return nil end
	local v2 = M.read_text(fields.url)
	if v2 == nil and M.is_something(fields.url) then return nil end
	local v3 = M.read_text(fields.title)
	if v3 == nil and M.is_something(fields.title) then return nil end
	local v4 = M.read_text(fields.shortText)
	if v4 == nil and M.is_something(fields.shortText) then return nil end
	local v5 = M.read_text(fields.type)
	if v5 == nil and M.is_something(fields.type) then return nil end
	local v6 = M.read_text(fields.classification)
	if v6 == nil and M.is_something(fields.classification) then return nil end
	local v7 = M.read_GameEmbedData(fields.embed)
	if v7 == nil and M.is_something(fields.embed) then return nil end
	local v8 = M.read_text(fields.coverUrl)
	if v8 == nil and M.is_something(fields.coverUrl) then return nil end
	local v9 = M.read_text(fields.stillCoverUrl)
	if v9 == nil and M.is_something(fields.stillCoverUrl) then return nil end
	local v10 = M.read_text(fields.createdAt)
	if v10 == nil and M.is_something(fields.createdAt) then return nil end
	local v11 = M.read_text(fields.publishedAt)
	if v11 == nil and M.is_something(fields.publishedAt) then return nil end
	local v12 = M.read_number(fields.minPrice)
	if v12 == nil and M.is_something(fields.minPrice) then return nil end
	local v13 = M.read_boolean(fields.canBeBought)
	if v13 == nil and M.is_something(fields.canBeBought) then return nil end
	local v14 = M.read_boolean(fields.hasDemo)
	if v14 == nil and M.is_something(fields.hasDemo) then return nil end
	local v15 = M.read_boolean(fields.inPressSystem)
	if v15 == nil and M.is_something(fields.inPressSystem) then return nil end
	local v16 = M.read_Platforms(fields.platforms)
	if v16 == nil and M.is_something(fields.platforms) then return nil end
	local v17 = M.read_List_of_text(fields.scannedPlatforms)
	if v17 == nil and M.is_something(fields.scannedPlatforms) then return nil end
	local v18 = M.read_User(fields.user)
	if v18 == nil and M.is_something(fields.user) then return nil end
	local v19 = M.read_number(fields.userId)
	if v19 == nil and M.is_something(fields.userId) then return nil end
	local v20 = M.read_Sale(fields.sale)
	if v20 == nil and M.is_something(fields.sale) then return nil end
	local v21 = M.read_number(fields.viewsCount)
	if v21 == nil and M.is_something(fields.viewsCount) then return nil end
	local v22 = M.read_number(fields.downloadsCount)
	if v22 == nil and M.is_something(fields.downloadsCount) then return nil end
	local v23 = M.read_number(fields.purchasesCount)
	if v23 == nil and M.is_something(fields.purchasesCount) then return nil end
	local v24 = M.read_boolean(fields.published)
	if v24 == nil and M.is_something(fields.published) then return nil end
	return { id = v1, url = v2, title = v3, shortText = v4, type = v5, classification = v6, embed = v7, coverUrl = v8, stillCoverUrl = v9, createdAt = v10, publishedAt = v11, minPrice = v12, canBeBought = v13, hasDemo = v14, inPressSystem = v15, platforms = v16, scannedPlatforms = v17, user = v18, userId = v19, sale = v20, viewsCount = v21, downloadsCount = v22, purchasesCount = v23, published = v24 }
end
--: is_function(M.read_Game, { Optional(Json) }, { Optional(Game) })

function M.write_BuildFile(value)
	--: is(value, BuildFile)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.id
	if v1 ~= nil then fields.id = M.write_number(v1) end
	local v2 = value.size
	if v2 ~= nil then fields.size = M.write_number(v2) end
	local v3 = value.state
	if v3 ~= nil then fields.state = M.write_text(v3) end
	local v4 = value.type
	if v4 ~= nil then fields.type = M.write_text(v4) end
	local v5 = value.subType
	if v5 ~= nil then fields.subType = M.write_text(v5) end
	local v6 = value.createdAt
	if v6 ~= nil then fields.createdAt = M.write_text(v6) end
	local v7 = value.updatedAt
	if v7 ~= nil then fields.updatedAt = M.write_text(v7) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_BuildFile, { BuildFile }, { Json })
function M.read_BuildFile(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.id)
	if v1 == nil and M.is_something(fields.id) then return nil end
	local v2 = M.read_number(fields.size)
	if v2 == nil and M.is_something(fields.size) then return nil end
	local v3 = M.read_text(fields.state)
	if v3 == nil and M.is_something(fields.state) then return nil end
	local v4 = M.read_text(fields.type)
	if v4 == nil and M.is_something(fields.type) then return nil end
	local v5 = M.read_text(fields.subType)
	if v5 == nil and M.is_something(fields.subType) then return nil end
	local v6 = M.read_text(fields.createdAt)
	if v6 == nil and M.is_something(fields.createdAt) then return nil end
	local v7 = M.read_text(fields.updatedAt)
	if v7 == nil and M.is_something(fields.updatedAt) then return nil end
	return { id = v1, size = v2, state = v3, type = v4, subType = v5, createdAt = v6, updatedAt = v7 }
end
--: is_function(M.read_BuildFile, { Optional(Json) }, { Optional(BuildFile) })

function M.write_List_of_BuildFile(value)
	--: is(value, List(BuildFile))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_BuildFile(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_BuildFile, { List(BuildFile) }, { Json })
function M.read_List_of_BuildFile(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(BuildFile))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_BuildFile(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_BuildFile, { Optional(Json) }, { Optional(List(BuildFile)) })

function M.write_Build(value)
	--: is(value, Build)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.id
	if v1 ~= nil then fields.id = M.write_number(v1) end
	local v2 = value.parentBuildId
	if v2 ~= nil then fields.parentBuildId = M.write_number(v2) end
	local v3 = value.state
	if v3 ~= nil then fields.state = M.write_text(v3) end
	local v4 = value.uploadId
	if v4 ~= nil then fields.uploadId = M.write_number(v4) end
	local v5 = value.gameId
	if v5 ~= nil then fields.gameId = M.write_number(v5) end
	local v6 = value.userId
	if v6 ~= nil then fields.userId = M.write_number(v6) end
	local v7 = value.version
	if v7 ~= nil then fields.version = M.write_number(v7) end
	local v8 = value.userVersion
	if v8 ~= nil then fields.userVersion = M.write_text(v8) end
	local v9 = value.files
	if v9 ~= nil then fields.files = M.write_List_of_BuildFile(v9) end
	local v10 = value.user
	if v10 ~= nil then fields.user = M.write_User(v10) end
	local v11 = value.upload
	if v11 ~= nil then fields.upload = M.write_Upload(v11) end
	local v12 = value.game
	if v12 ~= nil then fields.game = M.write_Game(v12) end
	local v13 = value.createdAt
	if v13 ~= nil then fields.createdAt = M.write_text(v13) end
	local v14 = value.updatedAt
	if v14 ~= nil then fields.updatedAt = M.write_text(v14) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Build, { Build }, { Json })
function M.read_Build(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.id)
	if v1 == nil and M.is_something(fields.id) then return nil end
	local v2 = M.read_number(fields.parentBuildId)
	if v2 == nil and M.is_something(fields.parentBuildId) then return nil end
	local v3 = M.read_text(fields.state)
	if v3 == nil and M.is_something(fields.state) then return nil end
	local v4 = M.read_number(fields.uploadId)
	if v4 == nil and M.is_something(fields.uploadId) then return nil end
	local v5 = M.read_number(fields.gameId)
	if v5 == nil and M.is_something(fields.gameId) then return nil end
	local v6 = M.read_number(fields.userId)
	if v6 == nil and M.is_something(fields.userId) then return nil end
	local v7 = M.read_number(fields.version)
	if v7 == nil and M.is_something(fields.version) then return nil end
	local v8 = M.read_text(fields.userVersion)
	if v8 == nil and M.is_something(fields.userVersion) then return nil end
	local v9 = M.read_List_of_BuildFile(fields.files)
	if v9 == nil and M.is_something(fields.files) then return nil end
	local v10 = M.read_User(fields.user)
	if v10 == nil and M.is_something(fields.user) then return nil end
	local v11 = M.read_Upload(fields.upload)
	if v11 == nil and M.is_something(fields.upload) then return nil end
	local v12 = M.read_Game(fields.game)
	if v12 == nil and M.is_something(fields.game) then return nil end
	local v13 = M.read_text(fields.createdAt)
	if v13 == nil and M.is_something(fields.createdAt) then return nil end
	local v14 = M.read_text(fields.updatedAt)
	if v14 == nil and M.is_something(fields.updatedAt) then return nil end
	return { id = v1, parentBuildId = v2, state = v3, uploadId = v4, gameId = v5, userId = v6, version = v7, userVersion = v8, files = v9, user = v10, upload = v11, game = v12, createdAt = v13, updatedAt = v14 }
end
--: is_function(M.read_Build, { Optional(Json) }, { Optional(Build) })

function M.write_Upload(value)
	--: is(value, Upload)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.id
	if v1 ~= nil then fields.id = M.write_number(v1) end
	local v2 = value.storage
	if v2 ~= nil then fields.storage = M.write_text(v2) end
	local v3 = value.host
	if v3 ~= nil then fields.host = M.write_text(v3) end
	local v4 = value.filename
	if v4 ~= nil then fields.filename = M.write_text(v4) end
	local v5 = value.displayName
	if v5 ~= nil then fields.displayName = M.write_text(v5) end
	local v6 = value.size
	if v6 ~= nil then fields.size = M.write_number(v6) end
	local v7 = value.channelName
	if v7 ~= nil then fields.channelName = M.write_text(v7) end
	local v8 = value.build
	if v8 ~= nil then fields.build = M.write_Build(v8) end
	local v9 = value.buildId
	if v9 ~= nil then fields.buildId = M.write_number(v9) end
	local v10 = value.type
	if v10 ~= nil then fields.type = M.write_text(v10) end
	local v11 = value.preorder
	if v11 ~= nil then fields.preorder = M.write_boolean(v11) end
	local v12 = value.demo
	if v12 ~= nil then fields.demo = M.write_boolean(v12) end
	local v13 = value.platforms
	if v13 ~= nil then fields.platforms = M.write_Platforms(v13) end
	local v14 = value.launchTargets
	if v14 ~= nil then fields.launchTargets = M.write_any(v14) end
	local v15 = value.launchTargetsSource
	if v15 ~= nil then fields.launchTargetsSource = M.write_text(v15) end
	local v16 = value.launchTargetsScannerVersion
	if v16 ~= nil then fields.launchTargetsScannerVersion = M.write_text(v16) end
	local v17 = value.launchTargetsExtractedSize
	if v17 ~= nil then fields.launchTargetsExtractedSize = M.write_number(v17) end
	local v18 = value.createdAt
	if v18 ~= nil then fields.createdAt = M.write_text(v18) end
	local v19 = value.updatedAt
	if v19 ~= nil then fields.updatedAt = M.write_text(v19) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Upload, { Upload }, { Json })
function M.read_Upload(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.id)
	if v1 == nil and M.is_something(fields.id) then return nil end
	local v2 = M.read_text(fields.storage)
	if v2 == nil and M.is_something(fields.storage) then return nil end
	local v3 = M.read_text(fields.host)
	if v3 == nil and M.is_something(fields.host) then return nil end
	local v4 = M.read_text(fields.filename)
	if v4 == nil and M.is_something(fields.filename) then return nil end
	local v5 = M.read_text(fields.displayName)
	if v5 == nil and M.is_something(fields.displayName) then return nil end
	local v6 = M.read_number(fields.size)
	if v6 == nil and M.is_something(fields.size) then return nil end
	local v7 = M.read_text(fields.channelName)
	if v7 == nil and M.is_something(fields.channelName) then return nil end
	local v8 = M.read_Build(fields.build)
	if v8 == nil and M.is_something(fields.build) then return nil end
	local v9 = M.read_number(fields.buildId)
	if v9 == nil and M.is_something(fields.buildId) then return nil end
	local v10 = M.read_text(fields.type)
	if v10 == nil and M.is_something(fields.type) then return nil end
	local v11 = M.read_boolean(fields.preorder)
	if v11 == nil and M.is_something(fields.preorder) then return nil end
	local v12 = M.read_boolean(fields.demo)
	if v12 == nil and M.is_something(fields.demo) then return nil end
	local v13 = M.read_Platforms(fields.platforms)
	if v13 == nil and M.is_something(fields.platforms) then return nil end
	local v14 = M.read_any(fields.launchTargets)
	if v14 == nil and M.is_something(fields.launchTargets) then return nil end
	local v15 = M.read_text(fields.launchTargetsSource)
	if v15 == nil and M.is_something(fields.launchTargetsSource) then return nil end
	local v16 = M.read_text(fields.launchTargetsScannerVersion)
	if v16 == nil and M.is_something(fields.launchTargetsScannerVersion) then return nil end
	local v17 = M.read_number(fields.launchTargetsExtractedSize)
	if v17 == nil and M.is_something(fields.launchTargetsExtractedSize) then return nil end
	local v18 = M.read_text(fields.createdAt)
	if v18 == nil and M.is_something(fields.createdAt) then return nil end
	local v19 = M.read_text(fields.updatedAt)
	if v19 == nil and M.is_something(fields.updatedAt) then return nil end
	return { id = v1, storage = v2, host = v3, filename = v4, displayName = v5, size = v6, channelName = v7, build = v8, buildId = v9, type = v10, preorder = v11, demo = v12, platforms = v13, launchTargets = v14, launchTargetsSource = v15, launchTargetsScannerVersion = v16, launchTargetsExtractedSize = v17, createdAt = v18, updatedAt = v19 }
end
--: is_function(M.read_Upload, { Optional(Json) }, { Optional(Upload) })

function M.write_CaveStats(value)
	--: is(value, CaveStats)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.installedAt
	if v1 ~= nil then fields.installedAt = M.write_text(v1) end
	local v2 = value.lastTouchedAt
	if v2 ~= nil then fields.lastTouchedAt = M.write_text(v2) end
	local v3 = value.secondsRun
	if v3 ~= nil then fields.secondsRun = M.write_number(v3) end
	local v4 = value.localSecondsRun
	if v4 ~= nil then fields.localSecondsRun = M.write_number(v4) end
	local v5 = value.localLastRunAt
	if v5 ~= nil then fields.localLastRunAt = M.write_text(v5) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_CaveStats, { CaveStats }, { Json })
function M.read_CaveStats(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.installedAt)
	if v1 == nil and M.is_something(fields.installedAt) then return nil end
	local v2 = M.read_text(fields.lastTouchedAt)
	if v2 == nil and M.is_something(fields.lastTouchedAt) then return nil end
	local v3 = M.read_number(fields.secondsRun)
	if v3 == nil and M.is_something(fields.secondsRun) then return nil end
	local v4 = M.read_number(fields.localSecondsRun)
	if v4 == nil and M.is_something(fields.localSecondsRun) then return nil end
	local v5 = M.read_text(fields.localLastRunAt)
	if v5 == nil and M.is_something(fields.localLastRunAt) then return nil end
	return { installedAt = v1, lastTouchedAt = v2, secondsRun = v3, localSecondsRun = v4, localLastRunAt = v5 }
end
--: is_function(M.read_CaveStats, { Optional(Json) }, { Optional(CaveStats) })

function M.write_CaveInstallInfo(value)
	--: is(value, CaveInstallInfo)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.installedSize
	if v1 ~= nil then fields.installedSize = M.write_number(v1) end
	local v2 = value.installLocation
	if v2 ~= nil then fields.installLocation = M.write_text(v2) end
	local v3 = value.installFolder
	if v3 ~= nil then fields.installFolder = M.write_text(v3) end
	local v4 = value.pinned
	if v4 ~= nil then fields.pinned = M.write_boolean(v4) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_CaveInstallInfo, { CaveInstallInfo }, { Json })
function M.read_CaveInstallInfo(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.installedSize)
	if v1 == nil and M.is_something(fields.installedSize) then return nil end
	local v2 = M.read_text(fields.installLocation)
	if v2 == nil and M.is_something(fields.installLocation) then return nil end
	local v3 = M.read_text(fields.installFolder)
	if v3 == nil and M.is_something(fields.installFolder) then return nil end
	local v4 = M.read_boolean(fields.pinned)
	if v4 == nil and M.is_something(fields.pinned) then return nil end
	return { installedSize = v1, installLocation = v2, installFolder = v3, pinned = v4 }
end
--: is_function(M.read_CaveInstallInfo, { Optional(Json) }, { Optional(CaveInstallInfo) })

function M.write_UserGameInteraction(value)
	--: is(value, UserGameInteraction)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.userId
	if v1 ~= nil then fields.userId = M.write_number(v1) end
	local v2 = value.gameId
	if v2 ~= nil then fields.gameId = M.write_number(v2) end
	local v3 = value.secondsRun
	if v3 ~= nil then fields.secondsRun = M.write_number(v3) end
	local v4 = value.lastRunAt
	if v4 ~= nil then fields.lastRunAt = M.write_text(v4) end
	local v5 = value.syncedAt
	if v5 ~= nil then fields.syncedAt = M.write_text(v5) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_UserGameInteraction, { UserGameInteraction }, { Json })
function M.read_UserGameInteraction(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.userId)
	if v1 == nil and M.is_something(fields.userId) then return nil end
	local v2 = M.read_number(fields.gameId)
	if v2 == nil and M.is_something(fields.gameId) then return nil end
	local v3 = M.read_number(fields.secondsRun)
	if v3 == nil and M.is_something(fields.secondsRun) then return nil end
	local v4 = M.read_text(fields.lastRunAt)
	if v4 == nil and M.is_something(fields.lastRunAt) then return nil end
	local v5 = M.read_text(fields.syncedAt)
	if v5 == nil and M.is_something(fields.syncedAt) then return nil end
	return { userId = v1, gameId = v2, secondsRun = v3, lastRunAt = v4, syncedAt = v5 }
end
--: is_function(M.read_UserGameInteraction, { Optional(Json) }, { Optional(UserGameInteraction) })

function M.write_Cave(value)
	--: is(value, Cave)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.id
	if v1 ~= nil then fields.id = M.write_text(v1) end
	local v2 = value.game
	if v2 ~= nil then fields.game = M.write_Game(v2) end
	local v3 = value.upload
	if v3 ~= nil then fields.upload = M.write_Upload(v3) end
	local v4 = value.build
	if v4 ~= nil then fields.build = M.write_Build(v4) end
	local v5 = value.stats
	if v5 ~= nil then fields.stats = M.write_CaveStats(v5) end
	local v6 = value.installInfo
	if v6 ~= nil then fields.installInfo = M.write_CaveInstallInfo(v6) end
	local v7 = value.interaction
	if v7 ~= nil then fields.interaction = M.write_UserGameInteraction(v7) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Cave, { Cave }, { Json })
function M.read_Cave(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.id)
	if v1 == nil and M.is_something(fields.id) then return nil end
	local v2 = M.read_Game(fields.game)
	if v2 == nil and M.is_something(fields.game) then return nil end
	local v3 = M.read_Upload(fields.upload)
	if v3 == nil and M.is_something(fields.upload) then return nil end
	local v4 = M.read_Build(fields.build)
	if v4 == nil and M.is_something(fields.build) then return nil end
	local v5 = M.read_CaveStats(fields.stats)
	if v5 == nil and M.is_something(fields.stats) then return nil end
	local v6 = M.read_CaveInstallInfo(fields.installInfo)
	if v6 == nil and M.is_something(fields.installInfo) then return nil end
	local v7 = M.read_UserGameInteraction(fields.interaction)
	if v7 == nil and M.is_something(fields.interaction) then return nil end
	return { id = v1, game = v2, upload = v3, build = v4, stats = v5, installInfo = v6, interaction = v7 }
end
--: is_function(M.read_Cave, { Optional(Json) }, { Optional(Cave) })

function M.write_List_of_Cave(value)
	--: is(value, List(Cave))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Cave(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_Cave, { List(Cave) }, { Json })
function M.read_List_of_Cave(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(Cave))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Cave(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_Cave, { Optional(Json) }, { Optional(List(Cave)) })

function M.write_Fetch_Caves_gives(value)
	--: is(value, Fetch_Caves_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.items
	if v1 ~= nil then fields.items = M.write_List_of_Cave(v1) end
	local v2 = value.nextCursor
	if v2 ~= nil then fields.nextCursor = M.write_text(v2) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Fetch_Caves_gives, { Fetch_Caves_gives }, { Json })
function M.read_Fetch_Caves_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_Cave(fields.items)
	if v1 == nil and M.is_something(fields.items) then return nil end
	local v2 = M.read_text(fields.nextCursor)
	if v2 == nil and M.is_something(fields.nextCursor) then return nil end
	return { items = v1, nextCursor = v2 }
end
--: is_function(M.read_Fetch_Caves_gives, { Optional(Json) }, { Optional(Fetch_Caves_gives) })

function M.write_Fetch_Cave_gives(value)
	--: is(value, Fetch_Cave_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.cave
	if v1 ~= nil then fields.cave = M.write_Cave(v1) end
	local v2 = value.windowsPrefixPath
	if v2 ~= nil then fields.windowsPrefixPath = M.write_text(v2) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Fetch_Cave_gives, { Fetch_Cave_gives }, { Json })
function M.read_Fetch_Cave_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Cave(fields.cave)
	if v1 == nil and M.is_something(fields.cave) then return nil end
	local v2 = M.read_text(fields.windowsPrefixPath)
	if v2 == nil and M.is_something(fields.windowsPrefixPath) then return nil end
	return { cave = v1, windowsPrefixPath = v2 }
end
--: is_function(M.read_Fetch_Cave_gives, { Optional(Json) }, { Optional(Fetch_Cave_gives) })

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

function M.write_InstallLocationSizeInfo(value)
	--: is(value, InstallLocationSizeInfo)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.installedSize
	if v1 ~= nil then fields.installedSize = M.write_number(v1) end
	local v2 = value.freeSize
	if v2 ~= nil then fields.freeSize = M.write_number(v2) end
	local v3 = value.totalSize
	if v3 ~= nil then fields.totalSize = M.write_number(v3) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_InstallLocationSizeInfo, { InstallLocationSizeInfo }, { Json })
function M.read_InstallLocationSizeInfo(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.installedSize)
	if v1 == nil and M.is_something(fields.installedSize) then return nil end
	local v2 = M.read_number(fields.freeSize)
	if v2 == nil and M.is_something(fields.freeSize) then return nil end
	local v3 = M.read_number(fields.totalSize)
	if v3 == nil and M.is_something(fields.totalSize) then return nil end
	return { installedSize = v1, freeSize = v2, totalSize = v3 }
end
--: is_function(M.read_InstallLocationSizeInfo, { Optional(Json) }, { Optional(InstallLocationSizeInfo) })

function M.write_InstallLocationSummary(value)
	--: is(value, InstallLocationSummary)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.id
	if v1 ~= nil then fields.id = M.write_text(v1) end
	local v2 = value.path
	if v2 ~= nil then fields.path = M.write_text(v2) end
	local v3 = value.sizeInfo
	if v3 ~= nil then fields.sizeInfo = M.write_InstallLocationSizeInfo(v3) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_InstallLocationSummary, { InstallLocationSummary }, { Json })
function M.read_InstallLocationSummary(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.id)
	if v1 == nil and M.is_something(fields.id) then return nil end
	local v2 = M.read_text(fields.path)
	if v2 == nil and M.is_something(fields.path) then return nil end
	local v3 = M.read_InstallLocationSizeInfo(fields.sizeInfo)
	if v3 == nil and M.is_something(fields.sizeInfo) then return nil end
	return { id = v1, path = v2, sizeInfo = v3 }
end
--: is_function(M.read_InstallLocationSummary, { Optional(Json) }, { Optional(InstallLocationSummary) })

function M.write_Install_Locations_Add_gives(value)
	--: is(value, Install_Locations_Add_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.installLocation
	if v1 ~= nil then fields.installLocation = M.write_InstallLocationSummary(v1) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Install_Locations_Add_gives, { Install_Locations_Add_gives }, { Json })
function M.read_Install_Locations_Add_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_InstallLocationSummary(fields.installLocation)
	if v1 == nil and M.is_something(fields.installLocation) then return nil end
	return { installLocation = v1 }
end
--: is_function(M.read_Install_Locations_Add_gives, { Optional(Json) }, { Optional(Install_Locations_Add_gives) })

function M.write_Install_Locations_Scan_gives(value)
	--: is(value, Install_Locations_Scan_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.numFoundItems
	if v1 ~= nil then fields.numFoundItems = M.write_number(v1) end
	local v2 = value.numImportedItems
	if v2 ~= nil then fields.numImportedItems = M.write_number(v2) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Install_Locations_Scan_gives, { Install_Locations_Scan_gives }, { Json })
function M.read_Install_Locations_Scan_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.numFoundItems)
	if v1 == nil and M.is_something(fields.numFoundItems) then return nil end
	local v2 = M.read_number(fields.numImportedItems)
	if v2 == nil and M.is_something(fields.numImportedItems) then return nil end
	return { numFoundItems = v1, numImportedItems = v2 }
end
--: is_function(M.read_Install_Locations_Scan_gives, { Optional(Json) }, { Optional(Install_Locations_Scan_gives) })

function M.write_SandboxOptions(value)
	--: is(value, SandboxOptions)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.type
	if v1 ~= nil then fields.type = M.write_text(v1) end
	local v2 = value.noNetwork
	if v2 ~= nil then fields.noNetwork = M.write_boolean(v2) end
	local v3 = value.allowEnv
	if v3 ~= nil then fields.allowEnv = M.write_List_of_text(v3) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_SandboxOptions, { SandboxOptions }, { Json })
function M.read_SandboxOptions(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.type)
	if v1 == nil and M.is_something(fields.type) then return nil end
	local v2 = M.read_boolean(fields.noNetwork)
	if v2 == nil and M.is_something(fields.noNetwork) then return nil end
	local v3 = M.read_List_of_text(fields.allowEnv)
	if v3 == nil and M.is_something(fields.allowEnv) then return nil end
	return { type = v1, noNetwork = v2, allowEnv = v3 }
end
--: is_function(M.read_SandboxOptions, { Optional(Json) }, { Optional(SandboxOptions) })

function M.write_LaunchDefaults(value)
	--: is(value, LaunchDefaults)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.sandbox
	if v1 ~= nil then fields.sandbox = M.write_boolean(v1) end
	local v2 = value.sandboxType
	if v2 ~= nil then fields.sandboxType = M.write_text(v2) end
	local v3 = value.sandboxNoNetwork
	if v3 ~= nil then fields.sandboxNoNetwork = M.write_boolean(v3) end
	local v4 = value.sandboxAllowEnv
	if v4 ~= nil then fields.sandboxAllowEnv = M.write_List_of_text(v4) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_LaunchDefaults, { LaunchDefaults }, { Json })
function M.read_LaunchDefaults(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_boolean(fields.sandbox)
	if v1 == nil and M.is_something(fields.sandbox) then return nil end
	local v2 = M.read_text(fields.sandboxType)
	if v2 == nil and M.is_something(fields.sandboxType) then return nil end
	local v3 = M.read_boolean(fields.sandboxNoNetwork)
	if v3 == nil and M.is_something(fields.sandboxNoNetwork) then return nil end
	local v4 = M.read_List_of_text(fields.sandboxAllowEnv)
	if v4 == nil and M.is_something(fields.sandboxAllowEnv) then return nil end
	return { sandbox = v1, sandboxType = v2, sandboxNoNetwork = v3, sandboxAllowEnv = v4 }
end
--: is_function(M.read_LaunchDefaults, { Optional(Json) }, { Optional(LaunchDefaults) })

function M.Meta_Authenticate(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Meta_Authenticate_takes)
	--: is(done, Function({ Optional(Meta_Authenticate_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.secret = M.write_text(arguments.secret)
	return connection.call("Meta.Authenticate", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Meta_Authenticate_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.Meta_Authenticate, { services.Connection, Meta_Authenticate_takes, Function({ Optional(Meta_Authenticate_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.Fetch_Caves(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Fetch_Caves_takes)
	--: is(done, Function({ Optional(Fetch_Caves_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	local v1 = arguments.limit
	if v1 ~= nil then own.limit = M.write_number(v1) end
	local v2 = arguments.search
	if v2 ~= nil then own.search = M.write_text(v2) end
	local v3 = arguments.sortBy
	if v3 ~= nil then own.sortBy = M.write_text(v3) end
	local v4 = arguments.filters
	if v4 ~= nil then own.filters = M.write_CavesFilters(v4) end
	local v5 = arguments.reverse
	if v5 ~= nil then own.reverse = M.write_boolean(v5) end
	local v6 = arguments.cursor
	if v6 ~= nil then own.cursor = M.write_text(v6) end
	local v7 = arguments.profileId
	if v7 ~= nil then own.profileId = M.write_number(v7) end
	return connection.call("Fetch.Caves", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Fetch_Caves_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.Fetch_Caves, { services.Connection, Fetch_Caves_takes, Function({ Optional(Fetch_Caves_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.Fetch_Cave(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Fetch_Cave_takes)
	--: is(done, Function({ Optional(Fetch_Cave_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.caveId = M.write_text(arguments.caveId)
	local v2 = arguments.profileId
	if v2 ~= nil then own.profileId = M.write_number(v2) end
	return connection.call("Fetch.Cave", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Fetch_Cave_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.Fetch_Cave, { services.Connection, Fetch_Cave_takes, Function({ Optional(Fetch_Cave_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.Uninstall_Perform(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Uninstall_Perform_takes)
	--: is(done, Function({ Optional(Map(String, Json)), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.caveId = M.write_text(arguments.caveId)
	local v2 = arguments.hard
	if v2 ~= nil then own.hard = M.write_boolean(v2) end
	return connection.call("Uninstall.Perform", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Map_of_any(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.Uninstall_Perform, { services.Connection, Uninstall_Perform_takes, Function({ Optional(Map(String, Json)), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.Install_Locations_Add(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Install_Locations_Add_takes)
	--: is(done, Function({ Optional(Install_Locations_Add_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	local v1 = arguments.id
	if v1 ~= nil then own.id = M.write_text(v1) end
	own.path = M.write_text(arguments.path)
	return connection.call("Install.Locations.Add", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Install_Locations_Add_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.Install_Locations_Add, { services.Connection, Install_Locations_Add_takes, Function({ Optional(Install_Locations_Add_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.Install_Locations_Scan(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Install_Locations_Scan_takes)
	--: is(done, Function({ Optional(Install_Locations_Scan_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	local v1 = arguments.legacyMarketPath
	if v1 ~= nil then own.legacyMarketPath = M.write_text(v1) end
	return connection.call("Install.Locations.Scan", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Install_Locations_Scan_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.Install_Locations_Scan, { services.Connection, Install_Locations_Scan_takes, Function({ Optional(Install_Locations_Scan_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.Launch(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Launch_takes)
	--: is(done, Function({ Optional(Map(String, Json)), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.caveId = M.write_text(arguments.caveId)
	local v2 = arguments.prereqsDir
	if v2 ~= nil then own.prereqsDir = M.write_text(v2) end
	local v3 = arguments.forcePrereqs
	if v3 ~= nil then own.forcePrereqs = M.write_boolean(v3) end
	local v4 = arguments.sandbox
	if v4 ~= nil then own.sandbox = M.write_boolean(v4) end
	local v5 = arguments.sandboxOptions
	if v5 ~= nil then own.sandboxOptions = M.write_SandboxOptions(v5) end
	local v6 = arguments.commandTemplate
	if v6 ~= nil then own.commandTemplate = M.write_text(v6) end
	local v7 = arguments.target
	if v7 ~= nil then own.target = M.write_text(v7) end
	local v8 = arguments.compatibilityLayer
	if v8 ~= nil then own.compatibilityLayer = M.write_text(v8) end
	local v9 = arguments.profileId
	if v9 ~= nil then own.profileId = M.write_number(v9) end
	local v10 = arguments.allowedStrategies
	if v10 ~= nil then own.allowedStrategies = M.write_List_of_text(v10) end
	local v11 = arguments.defaults
	if v11 ~= nil then own.defaults = M.write_LaunchDefaults(v11) end
	return connection.call("Launch", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Map_of_any(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.Launch, { services.Connection, Launch_takes, Function({ Optional(Map(String, Json)), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

return M
