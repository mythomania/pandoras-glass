-- What a C compiler knows of the system and the processor that it compiles for, and no header says.
--
-- platforms.find(name) -> a Platform, or an error. name: "linux-x86_64", "linux-aarch64" or "windows-x86_64", as in native/
--
--   long: how many bytes a `long` has. wide: and a wchar_t. has_unsigned_characters: whether `char`, and on Linux also wchar_t, has no sign.
--   defines: what compilers define by themselves. __GNUC__ is old enough that headers use no extension for which this one would be needed.
--   directories: of the C library's headers, in data/c/
--: Platform = { name = String, system = String, architecture = String, long = Number, wide = Number, has_unsigned_characters = Boolean,
--:     defines = Map(String, String), directories = List(String) }
local platforms = {}

local COMMON = { __GNUC__ = "4", __GNUC_MINOR__ = "2", __STDC__ = "1", __STDC_VERSION__ = "201112L", __CHAR_BIT__ = "8", __BYTE_ORDER__ = "1234",
	__ORDER_LITTLE_ENDIAN__ = "1234", __ORDER_BIG_ENDIAN__ = "4321", __STDC_HOSTED__ = "1" }
local LINUX = { __LP64__ = "1", _LP64 = "1", __SIZEOF_LONG__ = "8", __linux__ = "1", __unix__ = "1" }
-- https://learn.microsoft.com/en-us/cpp/preprocessor/predefined-macros. _WIN32_WINNT: Windows 10, below which nothing here is tried.
-- The calling conventions are all the same with 64 bits. __declspec says where a function is, or how it's aligned, and headers of processors' own instructions aren't needed.
local WINDOWS = { _WIN32 = "1", __SIZEOF_LONG__ = "4", _WIN32_WINNT = "0x0A00", WINVER = "0x0A00", NTDDI_VERSION = "0x0A000007", __MSVCRT__ = "1", _UCRT = "1", _WIN64 = "1",
	__MINGW32__ = "1", __MINGW64__ = "1", WIN32_LEAN_AND_MEAN = "1", UNICODE = "1", _UNICODE = "1",
	__cdecl = "", __stdcall = "", __fastcall = "", _cdecl = "", _stdcall = "", __int64 = "long long", __int32 = "int", __int16 = "short", __int8 = "char",
	["__SIZE_TYPE__"] = "unsigned long long", ["__PTRDIFF_TYPE__"] = "long long", ["__WCHAR_TYPE__"] = "unsigned short", ["__WINT_TYPE__"] = "unsigned short" }

local function both(one, other, architecture)
	--: is(one, Map(String, String)); is(other, Map(String, String)); is(architecture, String)
	local defines = { ["__" .. architecture .. "__"] = "1" }
	for name, value in pairs(one) do
		defines[name] = value
	end
	for name, value in pairs(other) do
		defines[name] = value
	end
	return defines
end

local function linux(architecture)
	--: is(architecture, String)
	local defines = both(COMMON, LINUX, architecture)
	if architecture == "aarch64" then
		defines["__CHAR_UNSIGNED__"] = "1"
	end
	return { name = "linux-" .. architecture, system = "linux", architecture = architecture, long = 8, wide = 4, has_unsigned_characters = architecture == "aarch64",
		defines = defines, directories = { "libc/" .. architecture .. "/", "libc/" } }
end
--: is_function(linux, { String }, { Platform })

local KNOWN = { ["linux-x86_64"] = linux("x86_64"), ["linux-aarch64"] = linux("aarch64"),
	["windows-x86_64"] = { name = "windows-x86_64", system = "windows", architecture = "x86_64", long = 4, wide = 2, has_unsigned_characters = false,
		defines = both(COMMON, WINDOWS, "x86_64"), directories = { "windows/" } } }
--: is(KNOWN, Map(String, Platform))

function platforms.find(name)
	--: is(name, String)
	return KNOWN[name] or error("nothing is known about the platform " .. name)
end
--: is_function(platforms.find, { String }, { Platform })

return platforms
