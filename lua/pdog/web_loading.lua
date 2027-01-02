-- What the program loads from the web by itself, as its rules (pdog.web_access) have it, for its parts.
--
--   web_loading.new(options) -> Loading
--     network: linux.network's. settings(), allow(rule): the rules for everything, as pdog.web_access has them. files, saving, now_unix_seconds, log: as elsewhere in the program. state, cache: folders; cache nil: nothing is kept
--     path_of(at): the path of a thing on the disk, or nil. place_of: search.indexed_source's PlaceOf. read_picture: image.image_reader's read
--   Loading:
--     access: an pdog.web_access. may_schema(address), allow_schema(host) -> why not, or nil; host nil: everything
--     get(address, path, is_once, told): told(bytes), or told(nil, why). path: of the document that has the picture, or nil. is_once: whatever the rules say
--     way: for pdog.viewers.document. drawn: for pdog.drawn_document
local document_way = require("pdog.viewers.document")
local drawn_document = require("pdog.drawn_document")
local indexed = require("search.indexed_source")
local on_disk = require("files.file_system")
local networks = require("net.network")
local paints = require("draw.paint")
local pictures = require("image.image_reader")
local remote_pictures = require("pdog.remote_images")
local results = require("results")
local rules = require("pdog.web_rules")
local savings = require("files.save_queue")
local sources = require("video.media_source")
local web_access = require("pdog.web_access")

--: local Network = networks.Network
--: local Fit = drawn_document.Fit
--: Options = { network = Network, settings = Function({}, { rules.Settings }), allow = Function({ rules.Rule }, { Optional(String) }), files = on_disk.FileSystem, saving = savings.SaveQueue, now_unix_seconds = Function({}, { Number }), log = Function({ String }, {}), state = String, cache = Optional(String),
--:     path_of = Function({ String }, { Optional(String) }), place_of = indexed.GetStorageProperties, read_picture = Function({ sources.MediaSource, pictures.ImageReadOptions, pictures.ImageReadCallback }, { pictures.Request }) }
--: is_data_type(Options)
--: Loading = { access = web_access.Access, may_schema = Function({ String }, { Boolean }), allow_schema = Function({ Optional(String) }, { Optional(String) }), get = Function({ String, Optional(String), Boolean, remote_pictures.Heard }, { results.Operation }), way = document_way.Web, drawn = drawn_document.Web }

local M = {}

local function anything(_) return true end
--: is(anything, remote_pictures.May)

function M.new(o)
	--: is(o, Options)
	--: returns(Loading)
	local access = web_access.new({ settings = o.settings, allow = o.allow, files = o.files, saving = o.saving, path = o.state .. "/web_access.json", log = o.log })
	local pictures = remote_pictures.new({ to = o.network.create_tcp_connector, secure = o.network.create_tls_connector, tools = o.network.dependencies, files = o.files, saving = o.saving, folder = o.cache and o.cache .. "/web_pictures" or nil, now_unix_seconds = o.now_unix_seconds, log = o.log })
	local function get(address, path, is_once, told)
		--: is(address, String); is(path, Optional(String)); is(is_once, Boolean); is(told, remote_pictures.Heard)
		--: returns(results.Operation)
		-- As with thumbnails: what is encrypted, or on a disk that goes, leaves nothing on this one.
		local cache = o.cache
		local place = path and cache and o.place_of(path, cache, nil)
		local function by_rules(other) return access.may(path, other, "picture") end
		--: is(by_rules, remote_pictures.May)
		local may = is_once and anything or by_rules
		return pictures.get(address, { may = may, may_keep = place ~= nil and place.is_encrypted == false and place.is_removable == false and place.needs_password == false }, told)
	end
	local own = { access = access, get = get, may_schema = function(address) return access.may(nil, address, "schema") end, allow_schema = function(host)
		local rule = {} --: is(rule, rules.Rule)
		if host then rule.host, rule.kind = host, "schema" end
		return o.allow(rule)
	end, way = { can_remember_for_all_files = true, has_file = function(at) return o.path_of(at) ~= nil end, allow = function(at, scope, address, done) access.allow(o.path_of(at), scope, address, done) end, has_own_permissions = function(at)
		local path = o.path_of(at)
		return path ~= nil and access.has_own(path)
	end, forget = function(at, done)
		local path = o.path_of(at)
		if path then access.forget(path, done) end
	end }, drawn = { may = function(path, address) return access.may(path, address, "picture") end, read = function(address, path, is_once, fit, done)
		local is_over = false
		local running = get(address, path, is_once, function(bytes, why)
			if not bytes then return done(nil, why) end
			o.read_picture({ path = nil, bytes = bytes, vector_image_scale = nil }, { max_output_size = { width = fit.width, height = fit.height } }, function(image, no) if not is_over then done(image, no) end end)
		end)
		return { cancel = function()
			is_over = true
			running.cancel()
		end }
	end } } --: is(own, Loading)
	return own
end

return M
