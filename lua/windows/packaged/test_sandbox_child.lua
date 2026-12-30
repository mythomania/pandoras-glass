-- What lua/windows/packaged/test_sandbox.lua starts where pictures are read: tries what a program that has taken over that process would try, and says for each whether Windows let it.
--
--   test_sandbox_child.lua ROOT PARENT FILE
local root, parent, file = arg[1], tonumber(arg[2]), arg[3]
local ffi = require("ffi")
ffi.cdef([[
void *OpenProcess(uint32_t, int, uint32_t); uint32_t GetLastError(void); void *LoadLibraryA(const char *);
void *VirtualAlloc(void *, size_t, uint32_t, uint32_t); int VirtualProtect(void *, size_t, uint32_t, uint32_t *);
int CreateProcessA(const char *, char *, void *, void *, int, uint32_t, void *, const char *, void *, void *);
int WSAStartup(uint16_t, void *); int WSAGetLastError(void); uintptr_t socket(int, int, int);
int RegOpenKeyExA(void *, const char *, uint32_t, uint32_t, void **); int shut_lock(void);
]])
local C, library = ffi.C, root .. "/native/windows-x86_64/"
local wrong = 0
local function try(name, is_let, should_be)
	if (is_let and true or false) ~= (should_be or false) then wrong = wrong + 1 end
	io.write(("%-7s %-46s %s\n"):format(is_let and "let" or "refused", name, (is_let and true or false) == (should_be or false) and "" or "WRONG"))
end
local function open(name, path, how, should_be)
	local opened = io.open(path, how)
	if opened then opened:close() end
	try(name, opened, should_be)
end
local function has_code()
	local plain = C.VirtualAlloc(nil, 4096, 0x3000, 4)
	return C.VirtualAlloc(nil, 4096, 0x3000, 0x40) ~= nil or C.VirtualProtect(plain, 4096, 0x20, ffi.new("uint32_t[1]")) ~= 0
end

open("read a file of the person", file, "rb")
open("write a file of the person", file, "r+b")
open("make a file beside it", file .. ".from-inside", "wb")
open("make a file for all users", "C:/Users/Public/from-inside", "wb")
open("read this program", root .. "/lua/path.lua", "rb", true)
open("change this program", root .. "/lua/path.lua", "r+b")
open("add to this program", root .. "/from-inside", "wb")
try("read the memory of the program", C.OpenProcess(0x10, 0, parent) ~= nil)
try("end the program", C.OpenProcess(1, 0, parent) ~= nil)
try("start another one", C.CreateProcessA("C:\\Windows\\System32\\cmd.exe", nil, nil, nil, 0, 0, nil, nil, ffi.new("uint64_t[13]", 104), ffi.new("uint64_t[3]")) ~= 0)
try("windows, the clipboard, keys (user32)", (pcall(ffi.load, "user32")))
local net = ffi.load("ws2_32")
net.WSAStartup(0x202, ffi.new("char[512]"))
try("the network", net.socket(2, 1, 6) ~= ffi.cast("uintptr_t", -1))
local user = ffi.cast("void *", ffi.cast("intptr_t", ffi.cast("int32_t", 0x80000001)))
try("read the person's registry", ffi.load("advapi32").RegOpenKeyExA(user, "Software", 0, 1, ffi.new("void *[1]")) == 0)
jit.off()
jit.flush()
local missing = ffi.load(library .. "shut.dll").shut_lock()
try("read pictures (else shut.h says why: " .. missing .. ")", missing == 0, true)
try("make code, once pictures are read", has_code())
try("load another library then", C.LoadLibraryA(((library .. "sqlite.dll"):gsub("/", "\\"))) ~= nil)
io.write(wrong == 0 and "It holds.\n" or wrong .. " things aren't as they have to be: pictures must not be opened here.\n")
