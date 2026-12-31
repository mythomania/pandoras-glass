-- Writes a Lua module with types from the description of a service (net.service_module):
--
--   bin/luajit lua/net/from_specifications/generate_module.lua KIND FILE [OPERATION ...] > lua/services/NAME.lua
--     KIND: openapi (JSON or YAML), discovery (Google's), smithy (AWS's), butlerd (itch.io's), codex, graphql (SDL, or the answer to graphql.QUESTION), or one of those that are here
--       already, without a FILE: dav, imap, ipp, irc, sftp. MCP has no file: a server says what it has when it's connected
--     Without an OPERATION, all of them. What couldn't be understood of the description is told on stderr.
local root = arg[0]:match("^(.*)lua/net/from_specifications/[^/]*$")
local formatted = loadfile(root .. "lua/pdog/formatted_text.lua")(root .. ".")
local modules = dofile(root .. "lua/sandbox.lua").modules(root .. "lua/")
local R = modules.require
local json = R("web.json")

local function slurp(path)
	local file = assert(io.open(path, "rb"))
	local text = file:read("*a")
	file:close()
	return text
end
local function own(name) return slurp(root .. "data/net/" .. name) end
local function document(path)
	local text = slurp(path)
	if text:find("^%s*{") then return assert(json.parse(text, 400)) end
	return assert(R("net.yaml").parse_yaml(text))
end

local HERE = {
	dav = function()
		return R("net.dav").service({ dav = own("rfc4918.dtd"), calendar = own("rfc4791.dtd"), contacts = own("rfc6352.dtd"), sync = own("rfc6578.dtd"), kinds = own("rfc5689.dtd"), added = own("dav.added.dtd") }, own("http-methods.txt")).service_description
	end,
	imap = function() return R("net.imap").speaker(own("imap.abnf") .. own("imap.added.abnf")).service_description end,
	ipp = function() return (R("net.ipp").describe(R("net.ipp").read(own("ipp.txt")), nil)) end,
	irc = function() return R("net.irc").read(own("irc.txt") .. own("irc.added.txt")).service_description end,
	sftp = function() return R("net.sftp").parse_description(own("sftp.packets")).service_description end,
}
local FILES = {
	openapi = function(path) return assert(R("net.openapi").read(document(path))).service_description end,
	discovery = function(path) return assert(R("net.discovery").read(document(path))).service_description end,
	smithy = function(path) return assert(R("net.smithy").read(document(path))).service_description end,
	butlerd = function(path) return R("net.butlerd").service_from_description(document(path)) end,
	codex = function(path) return R("net.codex").service_from_description(document(path)) end,
	graphql = function(path)
		local text = slurp(path)
		local graphql = R("net.graphql")
		return assert((text:find("^%s*{") and graphql.read(assert(json.parse(text, 400))) or graphql.parse(text))).service_description
	end,
}

local kind = arg[1]
local here, from = HERE[kind], FILES[kind]
if not here and not (from and arg[2]) then error("which kind, and which file?", 0) end
local service_description = here and here() or from(arg[2])
for _, gap in ipairs(service_description.gaps) do io.stderr:write(gap.place, ": ", gap.what, "\n") end
local names = { select(here and 2 or 3, unpack(arg)) }
io.write(formatted(R("net.service_module").write(service_description, #names > 0 and names or nil, "From " .. (here and kind or arg[2]:match("[^/]*$")) .. ".")))
