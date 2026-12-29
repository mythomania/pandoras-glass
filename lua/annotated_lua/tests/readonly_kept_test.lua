-- readonly_kept_test.lua [<seed> [<count>]]: kept_test.lua with a checker that has readonly on (readonly.lua)
local outside = ...
-- A copy, as kept_test.lua itself copies what it gets.
local own = { readonly_mode = "check" }
for name, value in pairs(outside) do own[name] = value end
return outside.load(outside.directory .. "tests/kept_test.lua")(own)
