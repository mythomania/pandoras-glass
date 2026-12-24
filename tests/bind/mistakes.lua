-- Mistakes to put into lua/bind/, to see whether the tests notice each. tests/bind/mistakes runs them.
--
--   luajit tests/bind/run.lua mistakes                  prints how many there are
--   luajit tests/bind/run.lua mistakes <n> <directory>  makes the nth in the lua/bind/ that is there, and prints how it has to
--                                                       be noticed ("random" or "any") and what it is
local outside = ...

-- What was wrong in the first version, as an attack on it found, or what would let the same through now. The random
-- libraries have to find each. For each: the file, what stands in it once, and what
-- stands there instead.
local HOLES = {
	{ "1: what a callback was shown outlives what it needs", "cells", "\t\t\t\tlink(cell, one)\n", "" },
	{ "2: the memory inside of a struct isn't kept", "derive", "if not keeps or keeps.word ~= \"keeps_nothing\" then", "if not keeps then" },
	{ "3: a claim about an older version vanishes", "derive", "if not order or order.word == \"needs_order\" and not ready then",
		"if order and order.word == \"needs_order\" and not ready then" },
	{ "3: a claim about an older version counts", "derive", "claim, version)\n", "claim, version)\n\tif true then return true end\n" },
	{ "4: a name stands for two types", "derive", "return name, \"the header has two types with the name \" .. name", "return name, \"\"",
		"core", "if known and known ~= text then", "if false then",
		"core", "if ffi.sizeof(own_type) ~= layout.size then", "if false then" },
	{ "5: one length in two units", "wrappers", "(size.scale ~= 1 and \" * \" .. size.scale or \"\")",
		"((param.sizes[1] or size).scale ~= 1 and \" * \" .. (param.sizes[1] or size).scale or \"\")" },
	{ "6: what C wrote into a field isn't checked", "wrappers", "if #checked > 0 then", "if #checked > 1000 then" },
	{ "7: something is ready although nobody prepared it", "derive", ",\n\tis_ready_after = \"an object that another function has to prepare\"", "" },
	{ "8: an object is free while what it lies in is in use", "cells",
		"\t\t\tfor other in pairs(cell and cell.keeps or NONE) do\n\t\t\t\tadd(other)\n\t\t\tend\n", "" },
	{ "8: an object is free while what lies in it is in use", "cells",
		"\t\t\tfor other in pairs(cell and cell.users or NONE) do\n\t\t\t\tadd(other)\n\t\t\tend\n", "" },
	{ "8: an object and what lies in it in one call", "cells", "elseif reaches(one, other) and (other_writes or not is_static(other))\n"
		.. "\t\t\t\tor reaches(other, one) and (one_writes or not is_static(one)) then", "elseif false then" },
	{ "9: calls that get nothing can't call back", "wrappers", "local back = { \"library.callback_count > 0\" }",
		"local back = { \"library.callback_count > 0 and core.list(\" .. table.concat(given, \", \") .. \")[1]\" }" },
	{ "10: a name stands for the numbers of two libraries", "core", "library.kinds[own_name] = { name = own_name, is_number = kind.is_number,\n"
		.. "\t\t\t\t\tregistry = kind.is_number and {} or objects }", "objects[own_name] = objects[own_name] or { name = own_name, "
		.. "is_number = kind.is_number, registry = kind.is_number and {} or objects }\n\t\t\t\tlibrary.kinds[own_name] = objects[own_name]" },
	{ "11: the same object twice in one call", "cells", "if one == other then\n\t\t\t\terror(label", "if false then\n\t\t\t\terror(label" },
	{ "12: files that a program wrote are read", "core", "core.is_in_use = true", "core.is_in_use = false" },
	{ "13: nothing says whose a result is", "derive", "\telse\n\t\tself:lack(lives and claims.show(lives.claim) .. \" isn't enough for an object",
		"\telseif lives then\n\t\tself:lack(lives and claims.show(lives.claim) .. \" isn't enough for an object" },
	{ "13: something ends that others need", "cells", "elseif not is_plain and cell.count > 1 then", "elseif false then",
		"cells", "if not ending or cell.count > 1 then", "if not ending or is_plain and cell.count > 1 then" },
}

-- Others. Any test may notice them.
local OTHERS = {
	{ "get reads one element too far", "core", "function class:get(i)\n\t\t\tif not (i >= 0 and i < self.length) then",
		"function class:get(i)\n\t\t\tif not (i >= 0 and i <= self.length) then" },
	{ "get takes negative indexes", "core", "function class:get(i)\n\t\t\tif not (i >= 0 and i < self.length) then",
		"function class:get(i)\n\t\t\tif not (i < self.length) then" },
	{ "get takes NaN", "core", "function class:get(i)\n\t\t\tif not (i >= 0 and i < self.length) then",
		"function class:get(i)\n\t\t\tif i < 0 or i >= self.length then" },
	{ "a field takes any index", "core", "if not (index >= 0 and index < memory.length) then\n\t\t\tout_of_range", "if false then\n\t\t\tout_of_range" },
	{ "set doesn't check whether C has the memory", "core", "\t\t\tif self.store.count ~= 0 then\n\t\t\t\twritable(self)\n\t\t\tend\n", "" },
	{ "what C has can be written", "core", "if memory.store.count ~= 0 then", "if false then" },
	{ "ranges may start below 0", "core", "if not (from >= 0 and count >= 0 and", "if not (count >= 0 and" },
	{ "ranges may have less than nothing", "core", "if not (from >= 0 and count >= 0 and", "if not (from >= 0 and" },
	{ "ranges may be one too long", "core", "from + count <= memory.length)", "from + count <= memory.length + 1)" },
	{ "copies may not overlap", "core", "layout.move = C.bind_memmove", "layout.move = function(to, from, n) fill(to, n) copy(to, from, n) end" },
	{ "a part doesn't keep the whole", "core", "return new_memory(layout, self.p + from, count, self, self.store)",
		"return new_memory(layout, self.p + from, count, nil, cells.new())" },
	{ "a view can be written", "core", "store.count, store.anchor = 1, text", "store.anchor = text" },
	{ "memory has no limit", "core", "not (size >= 0 and size < 2 ^ 31 / layout.size - 1) then", "false then" },
	{ "windows don't keep what they show", "core", "\t\t\tcells.keep(store, owners[index])\n", "" },
	{ "windows can be written", "core", "store.count = store.count + 1\n", "" },
	{ "a window of what is only shown stays", "core", "if owners[index].is_shown then", "if false then" },
	{ "memory may be shorter than C needs", "core", "elseif value.length < least then", "elseif false then" },
	{ "memories may overlap", "core", "if (one.is_written or two.is_written) and", "if false and" },
	{ "large numbers of C are rounded", "core", "if not (result <= EXACT and result >= -EXACT) then", "if false then" },
	{ "a text may fill its field", "core", "local most = is_text and count - 1 or count", "local most = count" },
	{ "a text in a field needs no end", "core", "if not C_string(cast(\"const char *\", memory.p + index) + offset, count):find(\"%z\") then", "if false then" },
	{ "what isn't set in a struct is given to C", "core", "if not link.nullable then", "if false then" },
	{ "lengths in structs are one too large", "core", "local size = value.length * link.scale", "local size = value.length * link.scale + 1" },
	{ "closed handles in structs are passed", "core", "cells.handle(label .. \".\" .. path, library.kinds[link.kind], value)",
		"if not value.cell then value = { cell = { pointer = 0 } } end" },
	{ "errors in callbacks get lost", "core", "error(call.message, 0)", "local _ = call" },
	{ "a callback goes on after an error", "core", "if call.failed then\n\t\t\t\treturn answer", "if false then\n\t\t\t\treturn answer" },
	{ "what a callback was given stays open", "core", "\t\t\tcells.hide(shown)\n", "" },
	{ "calls can be as deep as they like", "core", "if #running >= DEEPEST then", "if false then" },
	{ "what C gives up is freed at once", "core", "\t\t\tcells.note_gone(cell)\n", "\t\t\tcells.drop(cell)\n" },
	{ "all files have one digest", "core", "value = mix(value, room, math.ceil(filled / 8))", "" },
	{ "descriptors are written without a look", "core", "if not is_channel or not is_channel(cell.pointer) then", "if false then" },
	{ "descriptors that were received are new", "core", "cells.object(kind, number, ending, false, NONE, NONE)", "cells.object(kind, number, ending, true, NONE, NONE)" },
	{ "numbers have no lower limit", "checks", "not (value >= lo and value <= hi and value % 1 == 0)", "not (value <= hi and value % 1 == 0)" },
	{ "numbers have no upper limit", "checks", "not (value >= lo and value <= hi and value % 1 == 0)", "not (value >= lo and value % 1 == 0)" },
	{ "numbers don't have to be whole", "checks", "not (value >= lo and value <= hi and value % 1 == 0)", "not (value >= lo and value <= hi)" },
	{ "one bit of a flag is enough", "checks", "if bit.band(value, mask) == bit.tobit(mask) then", "if bit.band(value, mask) ~= 0 then" },
	{ "flags that belong to a case aren't asked for", "checks", "elseif bit.band(value, required) ~= bit.tobit(required) then", "elseif false then" },
	{ "any flags are taken", "checks", "if not values[bit.band(value, bit.bnot(seen))] then", "if false then" },
	{ "choices aren't checked", "checks", "if type(value) ~= \"number\" or not values[value] then", "if type(value) ~= \"number\" then" },
	{ "a String may have zero bytes", "checks", "elseif value:find(\"\\0\", 1, true) then", "elseif false then" },
	{ "another kind of handle is taken", "cells", "if type(value) ~= \"table\" or value.kind ~= kind then", "if type(value) ~= \"table\" then" },
	{ "handles in use are taken", "cells", "elseif cell.blocked ~= 0 or freeing > 0 then", "elseif freeing > 0 then" },
	{ "while C frees something, all else can be used", "cells", "elseif cell.blocked ~= 0 or freeing > 0 then", "elseif cell.blocked ~= 0 then" },
	{ "handles that nothing is known about are taken", "cells", "elseif cell.is_unknown then", "elseif false then",
		"cells", "cell.blocked = cell.blocked + (is_new and 0 or 1)", "", "cells", "cell.blocked = cell.blocked - (one.is_new and 0 or 1)", "" },
	{ "what is only shown can be kept", "cells", "if cell.is_shown and not refers then", "if false then" },
	{ "what C may change can be kept", "cells", "elseif cell.pointer and not cell.kind then", "elseif false then" },
	{ "two may keep each other", "cells", "if reaches(kept, keeper) or kept == keeper then", "if false then",
		"cells", "elseif reaches(one, other) and (other_writes or not is_static(other))\n"
			.. "\t\t\t\tor reaches(other, one) and (one_writes or not is_static(one)) then", "elseif false then" },
	{ "what a call writes to may end what the other needs", "cells", "(other_writes or not is_static(other))", "other_writes",
		"cells", "(one_writes or not is_static(one))", "one_writes" },
	{ "a callback is connected to nothing", "core", "cell.leads_back, library.callbacks[cell] = is_through, not is_through or nil",
		"library.callbacks[cell] = not is_through or nil" },
	{ "what is connected later doesn't lead back", "cells", "if keeper.leads_back ~= kept.leads_back then", "if false then" },
	{ "what is connected in a callback doesn't lead back", "cells", "if cell.leads_back and cell.count > 0 then", "if false then" },
	{ "calls don't ask what leads back", "wrappers", ".. \".leads_back\"\n", ".. \".leads_back and false\"\n" },
	{ "what somebody else has can keep", "cells", "if not keeper.is_new then", "if false then" },
	{ "keeping counts nothing", "cells", "kept.count = kept.count + 1", "" },
	{ "nothing is freed", "cells", "\t\t\t\t\t\tending.call(pointer)\n", "" },
	{ "what is freed still keeps others", "cells", "waiting[#waiting + 1] = kept\n\t\t\t\t\tend\n\t\t\t\t\t--", "\n\t\t\t\t\tend\n\t\t\t\t\t--" },
	{ "a second reference isn't given back", "cells", "\t\t\tending.call(pointer)\n\t\telseif ending then", "\t\telseif ending then" },
	{ "what lies in others doesn't keep them", "cells", "\t\t\t\t\tkeep(cell, owner)\n", "" },
	{ "any function ends any object", "cells", "if ending and ending.symbol ~= symbol then", "if false then" },
	{ "closing something of C's ends it", "cells", "if not ending or cell.count > 1 then", "if cell.count > 1 then" },
	{ "what a call uses can be ended", "cells", "cell.blocked, cell.count = cell.blocked + 1, cell.count + 1", "cell.count = cell.count + 1",
		"cells", "cell.blocked = cell.blocked - 1\n\t\t\tgone", "gone" },
	{ "closing leaves the handle open", "cells", "\t\thandle.cell = nil\n", "" },
	{ "closing leaves the finalizer", "cells", "\t\toutside.unguard(handle.guard)\n", "" },
	{ "a number that is given out again is the old object", "cells", "elseif cell and ending and (is_new or kind.is_number) then", "elseif false then" },
	{ "a shown object stays open", "cells", "\t\t\t\tif handle then\n\t\t\t\t\tempty(handle, cell)", "\t\t\t\tif false and handle then\n\t\t\t\t\tempty(handle, cell)" },
	{ "lengths are one too large", "wrappers", "or memory .. \".length\")", "or \"(\" .. memory .. \".length + 1)\")" },
	{ "a failure isn't noticed", "wrappers", "if test then\n\t\tlocal missing", "if false then\n\t\tlocal missing" },
	{ "C may write more than there was room for", "wrappers", "_place[0]) > \" .. own .. \"_size then", "_place[0]) > 1e99 then" },
	{ "the reason of a failure is an old one", "wrappers", "\t\tbody:add(\"core.errno[0] = 0\")\n", "" },
	{ "what C keeps isn't kept", "wrappers", "elseif param.keep == \"param\" then\n\t\t\tbody:add(", "elseif param.keep == \"param\" then\n\t\t\tlocal _ = (" },
	{ "nobody asks whether C keeps something", "derive", "self:lack(\"nothing says whether C keeps or ends `\"", "local _ = tostring(\"nothing says whether C keeps or ends `\"" },
	{ "a claim that no rule uses is fine", "derive", "self:lack(\"no rule uses the claim \"", "local _ = tostring(\"no rule uses the claim \"" },
	{ "a claim about another kind of thing is fine", "derive", "\t\t\tself:lack(\"the claim \" .. claims.show(fact.claim) .. \" can't be",
		"\t\t\tlocal _ = tostring(\"the claim \" .. claims.show(fact.claim) .. \" can't be" },
	{ "nobody asks what a number is without its flags", "derive", "if flags and not values then", "if false then" },
	{ "what goes in may be called static", "derive", "if not is_eternal and", "if not lives and",
		"derive", "if lives and not is_eternal and", "if false and" },
	{ "claims may contradict each other", "derive", "self:lack(\"the claims contradict each other about `\"", "local _ = tostring(\"the claims contradict each other about `\"" },
	{ "nobody asks which numbers are safe", "derive", "self:lack(\"nothing says which numbers are safe for `\"", "local _ = tostring(\"nothing says which numbers are safe for `\"" },
	{ "nobody asks whether any content is safe", "derive", "self:lack(\"nothing says whether any content of `\"", "local _ = tostring(\"nothing says whether any content of `\"" },
	{ "nobody asks for new objects", "derive", "self:lack(\"nothing says that nobody else has the result, which keeps `\"", "local _ = tostring(\"nothing says that nobody else has the result, which keeps `\"" },
}

local first = outside.arguments[1]
if not first then
	outside.print(#HOLES + #OTHERS)
	return
end
local number = tonumber(first)
local mistake = HOLES[number] or OTHERS[number - #HOLES]
for index = 2, #mistake, 3 do
	local path, old = outside.arguments[2] .. "/" .. mistake[index] .. ".lua", mistake[index + 1]
	local source = outside.read(path)
	local from, to = source:find(old, 1, true)
	if not from or source:find(old, to + 1, true) then
		error("not once in " .. mistake[index] .. ".lua: " .. old)
	end
	outside.write(path, source:sub(1, from - 1) .. mistake[index + 2] .. source:sub(to + 1))
end
outside.print((HOLES[number] and "random " or "any ") .. mistake[1])
