-- What the library uses of the computer that it runs on, whichever that is: takes the impls for its system and hands them out as one table. It is outside
-- (sandbox.lua): the file that starts a program installs the library's modules and loads this file with dofile.
--
--   open(opts) -> sys, as linux.system describes both; windows.system gives the same, and what a system doesn't have is nil there
return function(opts)
	return dofile(opts.root .. (jit.os == "Windows" and "/lua/windows.lua" or "/lua/linux.lua"))(opts)
end
