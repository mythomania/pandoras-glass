-- pipewire_connections({ dump, link }) -> the connections.Connections of PipeWire. Each a Runner (repositories.running): dump of pw-dump, link of pw-link. Their environment says which server.
--
-- WirePlumber connects what plays by itself, and does so again when a device comes or goes: what is changed here can be changed back by it. PipeWire has an older kind of MIDI ports and one for
-- MIDI 2 ("UMP"); both are "midi" here, as it converts between them.
local connecting = require("sounds.connecting")
local connections = require("sounds.connections")
local following = require("sounds.following")
local json = require("web.json")
local pw_dump = require("commands.made.pw_dump")
local pw_link = require("commands.made.pw_link")
local results = require("results")
local running = require("repositories.running")
local schema = require("net.schema")

--: local Fields = schema.Fields
--: Options = { dump = running.Runner, link = running.Runner }

local NONE = {} --: is(NONE, Fields)
local DEEPEST = 64
local DIRECTIONS = { ["in"] = "takes", out = "gives" }
--: is(DIRECTIONS, Map(String, connections.Direction))

local function kind_of(format)
	--: is(format, String)
	-- "8 bit raw midi", "32 bit raw UMP" and "32 bit float mono audio" (spa/param/audio/raw.h, pipewire/impl-port.c)
	if format:find("midi", 1, true) or format:find("UMP", 1, true) then return "midi" end
	return format:find("audio", 1, true) and "sound" or nil
end
--: is_function(kind_of, { String }, { Optional(connections.Kind) })

return function(options)
	--: is(options, Options)
	local function look(steps, fail, next_)
		--: is(steps, results.Steps)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ connecting.Graph }, {}))
		following.look(options.dump, steps, pw_dump.itself.call({ pw_dump.itself.no_colors() }), fail, function(output)
			local read, why = json.read(output, DEEPEST)
			if read == nil then return fail(results.failed("pw-dump told something else than what there is: " .. (why or ""))) end
			local graph, names = { ports = {}, links = {} }, {}
			--: is(graph, connecting.Graph)
			--: is(names, Map(Number, String))
			local ports = {} --: is(ports, List(Fields))
			for _, one in ipairs(schema.items(read) or {}) do
				local fields = schema.fields(one) or NONE
				local info, kind, number = schema.fields(fields.info) or NONE, schema.text(fields.type), schema.number(fields.id)
				local properties = schema.fields(info.props) or NONE
				if kind == "PipeWire:Interface:Node" and number then
					names[number] = schema.text(properties["node.description"]) or schema.text(properties["application.name"]) or schema.text(properties["node.name"]) or ""
				elseif kind == "PipeWire:Interface:Port" then ports[#ports + 1] = fields
				elseif kind == "PipeWire:Interface:Link" then
					local from, to = schema.number(info["output-port-id"]), schema.number(info["input-port-id"])
					if from and to then graph.links[#graph.links + 1] = { from = from, to = to } end
				end
			end
			for _, one in ipairs(ports) do
				local properties = schema.fields((schema.fields(one.info) or NONE).props) or NONE
				local number, serial, node = schema.number(one.id), schema.number(properties["object.serial"]), schema.number(properties["node.id"])
				local kind, direction = kind_of(schema.text(properties["format.dsp"]) or ""), DIRECTIONS[schema.text(properties["port.direction"]) or ""]
				if number and serial and kind and direction then
					graph.ports[#graph.ports + 1] = { key = tostring(serial), number = number, owner_name = names[node or -1] or "", name = schema.text(properties["port.name"]) or "", kind = kind, direction = direction }
				end
			end
			next_(graph)
		end)
	end
	--: is_function(look, { results.Steps, Function({ results.Trouble }, {}), Function({ connecting.Graph }, {}) }, {})

	local function change(steps, from, to, is_wanted, fail, next_)
		--: is(steps, results.Steps)
		--: is(from, connecting.End)
		--: is(to, connecting.End)
		--: is(is_wanted, Boolean)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({}, {}))
		local program = pw_link.itself
		running.run(options.link, steps, program.call({ is_wanted and program.wait() or program.disconnect(), program.raw(tostring(from.number)), program.raw(tostring(to.number)) }), fail, function() next_() end)
	end
	--: is_function(change, { results.Steps, connecting.End, connecting.End, Boolean, Function({ results.Trouble }, {}), Function({}, {}) }, {})

	-- It writes all there is at first, and then what changed.
	local hear = following.changes(options.dump, pw_dump.itself.call({ pw_dump.itself.monitor(), pw_dump.itself.no_colors() }), function(output) return output:find("\n]", 1, true) ~= nil end, nil)
	return connecting.connections(options.dump.tools, look, change, function(follower)
		--: is(follower, results.Follower(connections.SomethingChanged))
		return hear({ started = follower.started, interrupted = follower.interrupted, heard = function() follower.heard({}) end })
	end)
end
