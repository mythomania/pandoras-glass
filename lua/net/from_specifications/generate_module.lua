-- Writes a Lua module with declared types for the operations of a service (net.service_module_writer):
--
--   bin/luajit lua/net/from_specifications/generate_module.lua KIND [FILE] [OPERATION ...] > lua/services/NAME.lua
--     KIND with a FILE: openapi (JSON or YAML), discovery (Google), smithy (AWS), butlerd (itch.io), codex, or graphql (SDL, or the
--     response to graphql.INTROSPECTION_QUERY).
--     KIND without a FILE, because data/net has the specification: dav, imap, ipp, irc or sftp.
--     OPERATION: Only write these operations. Without any, all are written.
--
-- Parts of the description that aren't supported are reported on stderr. MCP has no description to read: A server lists its operations only
-- when connected.
local root = arg[0]:match("^(.*)lua/net/from_specifications/[^/]*$")
local format_code = loadfile(root .. "lua/pdog/formatted_text.lua")(root .. ".")
local modules = dofile(root .. "lua/sandbox.lua").modules(root .. "lua/")
local load_module = modules.require
local json = load_module("web.json")

local function read_file(path)
	local file = assert(io.open(path, "rb"))
	local text = file:read("*a")
	file:close()
	return text
end
local function read_specification(name) return read_file(root .. "data/net/" .. name) end
local function read_document(path)
	local text = read_file(path)
	if text:find("^%s*{") then return assert(json.parse(text, 400)) end
	return assert(load_module("net.yaml").parse_yaml(text))
end

local SERVICE_READERS = {
	dav = function()
		return load_module("net.dav").service_from_specifications({ webdav_dtd = read_specification("rfc4918.dtd"), caldav_dtd = read_specification("rfc4791.dtd"), carddav_dtd = read_specification("rfc6352.dtd"), sync_collection_dtd = read_specification("rfc6578.dtd"), extended_mkcol_dtd = read_specification("rfc5689.dtd"), supplement_dtd = read_specification("dav.added.dtd") }, read_specification("http-methods.txt")).service_description
	end,
	imap = function() return load_module("net.imap").create_grammar(read_specification("imap.abnf") .. read_specification("imap.added.abnf")).service_description end,
	ipp = function() return (load_module("net.ipp").service_from_registry(load_module("net.ipp").parse_registry(read_specification("ipp.txt")), nil)) end,
	irc = function() return load_module("net.irc").protocol_from_text(read_specification("irc.txt") .. read_specification("irc.added.txt")).service_description end,
	sftp = function() return load_module("net.sftp").parse_description(read_specification("sftp.packets")).service_description end,
}
local SERVICE_FILE_READERS = {
	openapi = function(path) return assert(load_module("net.openapi").service_from_document(read_document(path))).service_description end,
	discovery = function(path) return assert(load_module("net.discovery").service_from_document(read_document(path))).service_description end,
	smithy = function(path) return assert(load_module("net.smithy").service_from_model(read_document(path))).service_description end,
	butlerd = function(path) return load_module("net.butlerd").service_from_description(read_document(path)) end,
	codex = function(path) return load_module("net.codex").service_from_description(read_document(path)) end,
	graphql = function(path)
		local text = read_file(path)
		local graphql = load_module("net.graphql")
		return assert((text:find("^%s*{") and graphql.service_from_introspection(assert(json.parse(text, 400))) or graphql.service_from_sdl(text))).service_description
	end,
}

local kind = arg[1]
local read_service, read_service_file = SERVICE_READERS[kind], SERVICE_FILE_READERS[kind]
if not read_service and not (read_service_file and arg[2]) then error("which kind, and which file?", 0) end
local service_description = read_service and read_service() or read_service_file(arg[2])
for _, gap in ipairs(service_description.gaps) do io.stderr:write(gap.schema_path, ": ", gap.problem, "\n") end
local operation_names = { select(read_service and 2 or 3, unpack(arg)) }
io.write(format_code(load_module("net.service_module_writer").format_module(service_description, #operation_names > 0 and operation_names or nil, "From " .. (read_service and kind or arg[2]:match("[^/]*$")) .. ".")))
