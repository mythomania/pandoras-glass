-- What the program loads from the web by itself, as its rules (everything.web_access) have it, for its parts.
--
--   web_loading.new(options) -> Loading
--     network: linux.network's. settings(), change(f): the rules for everything, as everything.web_access has them. files, saving, unix_time, log: as elsewhere in the program. state, cache: folders; cache nil: nothing is kept
--     path_of(at): the path of a thing on the disk, or nil. place_of: finding.indexed's PlaceOf. read_picture: picture.picture's read
--   Loading:
--     access: an everything.web_access. may_schema(address), allow_schema(host) -> why not, or nil; host nil: everything
--     get(address, path, is_once, told): told(bytes), or told(nil, why). path: of the document that has the picture, or nil. is_once: whatever the rules say
--     way: for everything.ways.document. drawn: for everything.drawn_document
local document_way = require("everything.ways.document")
local drawn_document = require("everything.drawn_document")
local indexed = require("finding.indexed")
local on_disk = require("files.on_disk")
local paints = require("draw.paint")
local remote_pictures = require("everything.remote_pictures")
local results = require("results")
local rules = require("everything.web_rules")
local savings = require("files.saving")
local streams = require("net.streams")
local visiting = require("net.visiting")
local web_access = require("everything.web_access")

--: Network = { to = Function({ String, Number, remote_pictures.Allowed }, { streams.Reach }), secure = Function({ String, Number, remote_pictures.Allowed }, { Optional(streams.Reach), Optional(String) }), tools = visiting.Tools }
--: local Fit = drawn_document.Fit
--: ReadPicture = Function({ { bytes = String }, { fit = Fit }, Function({ Optional(paints.Image), Optional(String) }, {}) }, {})
--: Options = { network = Network, settings = Function({}, { rules.Settings }), change = Function({ Function({ rules.Settings }, {}) }, { Optional(String) }), files = on_disk.Files, saving = savings.Saving, unix_time = Function({}, { Number }), log = Function({ String }, {}), state = String, cache = Optional(String),
--:     path_of = Function({ String }, { Optional(String) }), place_of = indexed.PlaceOf, read_picture = ReadPicture }
--: Loading = { access = web_access.Access, may_schema = Function({ String }, { Boolean }), allow_schema = Function({ Optional(String) }, { Optional(String) }), get = Function({ String, Optional(String), Boolean, remote_pictures.Heard }, { results.Running }), way = document_way.Web, drawn = drawn_document.Web }

local M = {}

local function anything(_) return true end
--: is(anything, remote_pictures.May)

function M.new(o)
	--: is(o, Options)
	local access = web_access.new({ settings = o.settings, change = o.change, files = o.files, saving = o.saving, path = o.state .. "/web_access.json", log = o.log })
	local pictures = remote_pictures.new({ to = o.network.to, secure = o.network.secure, tools = o.network.tools, files = o.files, saving = o.saving, folder = o.cache and o.cache .. "/web_pictures" or nil, unix_time = o.unix_time, log = o.log })
	local function get(address, path, is_once, told)
		--: is(address, String); is(path, Optional(String)); is(is_once, Boolean); is(told, remote_pictures.Heard)
		-- As with thumbnails: what is encrypted, or on a disk that goes, leaves nothing on this one.
		local cache = o.cache
		local place = path and cache and o.place_of(path, cache, nil)
		local function by_rules(other) return access.may(path, other, "picture") end
		--: is(by_rules, remote_pictures.May)
		local may = is_once and anything or by_rules
		return pictures.get(address, { may = may, may_keep = place ~= nil and place.is_encrypted == false and place.is_removable == false and place.needs_password == false }, told)
	end
	--: is_function(get, { String, Optional(String), Boolean, remote_pictures.Heard }, { results.Running })
	local own = { access = access, get = get, may_schema = function(address) return access.may(nil, address, "schema") end, allow_schema = function(host)
		local rule = {} --: is(rule, rules.Rule)
		if host then rule.host, rule.kind = host, "schema" end
		return o.change(function(settings) settings.allow[#settings.allow + 1] = rule end)
	end, way = { is_general = true, has_file = function(at) return o.path_of(at) ~= nil end, allow = function(at, scope, address, done) access.allow(o.path_of(at), scope, address, done) end, has_own = function(at)
		local path = o.path_of(at)
		return path ~= nil and access.has_own(path)
	end, forget = function(at, done)
		local path = o.path_of(at)
		if path then access.forget(path, done) end
	end }, drawn = { may = function(path, address) return access.may(path, address, "picture") end, read = function(address, path, is_once, fit, done)
		local is_over = false
		local running = get(address, path, is_once, function(bytes, why)
			if not bytes then return done(nil, why) end
			o.read_picture({ bytes = bytes }, { fit = fit }, function(image, no) if not is_over then done(image, no) end end)
		end)
		return { stop = function()
			is_over = true
			running.stop()
		end }
	end } } --: is(own, Loading)
	return own
end
--: is_function(M.new, { Options }, { Loading })

return M
