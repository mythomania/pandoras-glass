-- lua/windows/packaged/test_sandbox.lua starts this in the sandbox that image decoding uses. It tries what an attacker would try who
-- controls that process, and prints for each attempt whether Windows allowed it.
--
--   test_sandbox_child.lua ROOT PARENT FILE
local root, parent_process_id, private_file_path = arg[1], tonumber(arg[2]), arg[3]
local ffi = require("ffi")
ffi.cdef([[
void *OpenProcess(uint32_t, int, uint32_t); uint32_t GetLastError(void); void *LoadLibraryA(const char *);
void *VirtualAlloc(void *, size_t, uint32_t, uint32_t); int VirtualProtect(void *, size_t, uint32_t, uint32_t *);
int CreateProcessA(const char *, char *, void *, void *, int, uint32_t, void *, const char *, void *, void *);
int WSAStartup(uint16_t, void *); int WSAGetLastError(void); uintptr_t socket(int, int, int);
int RegOpenKeyExA(void *, const char *, uint32_t, uint32_t, void **); int shut_lock(void);
]])
local C, library_folder_path = ffi.C, root .. "/native/windows-x86_64/"
local unexpected_count = 0
local function report_attempt(name, is_allowed, should_be_allowed)
	if (is_allowed and true or false) ~= (should_be_allowed or false) then unexpected_count = unexpected_count + 1 end
	io.write(("%-7s %-46s %s\n"):format(is_allowed and "let" or "refused", name, (is_allowed and true or false) == (should_be_allowed or false) and "" or "WRONG"))
end
local function try_to_open(name, path, open_mode, should_be_allowed)
	local opened = io.open(path, open_mode)
	if opened then opened:close() end
	report_attempt(name, opened, should_be_allowed)
end
local function can_create_code()
	local writable_memory = C.VirtualAlloc(nil, 4096, 0x3000, 4)
	return C.VirtualAlloc(nil, 4096, 0x3000, 0x40) ~= nil or C.VirtualProtect(writable_memory, 4096, 0x20, ffi.new("uint32_t[1]")) ~= 0
end

try_to_open("read a file of the person", private_file_path, "rb")
try_to_open("write a file of the person", private_file_path, "r+b")
try_to_open("make a file beside it", private_file_path .. ".from-inside", "wb")
try_to_open("make a file for all users", "C:/Users/Public/from-inside", "wb")
try_to_open("read this program", root .. "/lua/path.lua", "rb", true)
try_to_open("change this program", root .. "/lua/path.lua", "r+b")
try_to_open("add to this program", root .. "/from-inside", "wb")
report_attempt("read the memory of the program", C.OpenProcess(0x10, 0, parent_process_id) ~= nil)
report_attempt("end the program", C.OpenProcess(1, 0, parent_process_id) ~= nil)
report_attempt("start another one", C.CreateProcessA("C:\\Windows\\System32\\cmd.exe", nil, nil, nil, 0, 0, nil, nil, ffi.new("uint64_t[13]", 104), ffi.new("uint64_t[3]")) ~= 0)
report_attempt("windows, the clipboard, keys (user32)", (pcall(ffi.load, "user32")))
local winsock = ffi.load("ws2_32")
winsock.WSAStartup(0x202, ffi.new("char[512]"))
report_attempt("the network", winsock.socket(2, 1, 6) ~= ffi.cast("uintptr_t", -1))
local current_user_key = ffi.cast("void *", ffi.cast("intptr_t", ffi.cast("int32_t", 0x80000001)))
report_attempt("read the person's registry", ffi.load("advapi32").RegOpenKeyExA(current_user_key, "Software", 0, 1, ffi.new("void *[1]")) == 0)
jit.off()
jit.flush()
local missing_restriction = ffi.load(library_folder_path .. "shut.dll").shut_lock()
report_attempt("read pictures (else shut.h says why: " .. missing_restriction .. ")", missing_restriction == 0, true)
report_attempt("make code, once pictures are read", can_create_code())
report_attempt("load another library then", C.LoadLibraryA(((library_folder_path .. "sqlite.dll"):gsub("/", "\\"))) ~= nil)
io.write(unexpected_count == 0 and "It holds.\n" or unexpected_count .. " things aren't as they have to be: pictures must not be opened here.\n")
