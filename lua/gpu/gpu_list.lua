-- The graphics cards of this computer, as the kernel lists them, without asking any driver of Vulkan: some open every card to list them.
--
--   cards.list(files) -> List(Card). files: list_directory and read_file of files.file_system
--   cards.pick(list, which, major, minor) -> the Card, or nil. which: "auto", or the PCI id of one, such as "1002:744c"; major,
--     minor: the file in /dev/dri of the one that the compositor uses, or nil if that isn't known
--   cards.drivers(card, libraries) -> those of these drivers of Vulkan (gpu.drivers) that may be for it, the usual one first
--
-- https://docs.kernel.org/gpu/drm-uapi.html, and the attributes `uevent` and `dev` of
-- https://docs.kernel.org/driver-api/driver-model/overview.html
local paths = require("path")

local Files = {} --: is_interface(Files)
function Files.list_directory(directory_path)
	--: is(directory_path, String)
	--: returns(Optional(List(paths.DirectoryEntry)), Optional(String))
end
function Files.read_file(file_path)
	--: is(file_path, String)
	--: returns(Optional(String), Optional(String))
end
-- id: "vendor:device" of PCI in lowercase, or "" if it's built in differently. driver: the kernel's. nodes: { major, minor } of its files in
-- /dev/dri; paths: these files. is_showing: whether a screen is connected to it
--: Card = { id = String, driver = String, nodes = List(List(Number)), paths = List(String), is_showing = Boolean }

local M = {}

local ALL = "/sys/class/drm"

-- What the library of a driver of Vulkan has in its name, by the kernel's driver.
local NAMES = {
	amdgpu = { "radeon", "amdvlk" }, radeon = { "radeon" }, i915 = { "intel" }, xe = { "intel" }, nouveau = { "nouveau" }, nvidia = { "nvidia" }, asahi = { "asahi" },
	v3d = { "broadcom" }, vc4 = { "broadcom" }, msm = { "freedreno" }, panfrost = { "panfrost" }, panthor = { "panfrost" }, powervr = { "powervr" },
	["virtio-pci"] = { "virtio", "gfxstream" },
}
--: is(NAMES, Map(String, List(String)))
-- Mesa's driver that calculates on the processor.
local SOFTWARE = "_lvp"

function M.list(files)
	--: is(files, Files)
	--: returns(List(Card))
	local entries = files.list_directory(ALL) or {}
	local all = {}
	--: is(all, List(Card))
	for _, entry in ipairs(entries) do
		if entry.name:find("^card%d+$") then
			local device = ALL .. "/" .. entry.name .. "/device"
			local about = files.read_file(device .. "/uevent") or ""
			local card = { id = (about:match("PCI_ID=(%x+:%x+)") or ""):lower(), driver = about:match("DRIVER=([^\n]+)") or "", nodes = {}, paths = {}, is_showing = false }
			--: is(card, Card)
			for _, node in ipairs(files.list_directory(device .. "/drm") or {}) do
				local major, minor = (files.read_file(device .. "/drm/" .. node.name .. "/dev") or ""):match("^(%d+):(%d+)")
				if major and minor then
					card.nodes[#card.nodes + 1] = { tonumber(major) or 0, tonumber(minor) or 0 }
					card.paths[#card.paths + 1] = "/dev/dri/" .. node.name
				end
			end
			for _, other in ipairs(entries) do
				if other.name:sub(1, #entry.name + 1) == entry.name .. "-" and (files.read_file(ALL .. "/" .. other.name .. "/status") or ""):find("^connected") then card.is_showing = true end
			end
			all[#all + 1] = card
		end
	end
	return all
end

function M.pick(list, which, major, minor)
	--: is(list, List(Card)); is(which, String); is(major, Optional(Number)); is(minor, Optional(Number))
	--: returns(Optional(Card))
	local first, showing = nil, nil
	--: is(first, Optional(Card)); is(showing, Optional(Card))
	for _, card in ipairs(list) do
		if which == "auto" or card.id == which:lower() then
			for _, node in ipairs(card.nodes) do
				if node[1] == major and node[2] == minor then return card end
			end
			first = first or card
			if card.is_showing then showing = showing or card end
		end
	end
	return showing or first
end

function M.drivers(card, libraries)
	--: is(card, Card); is(libraries, List(String))
	--: returns(List(String))
	local fitting, names = {}, NAMES[card.driver]
	--: is(fitting, List(String))
	for _, name in ipairs(names or { "" }) do
		for _, library in ipairs(libraries) do
			local own = (library:match("[^/]*$") or ""):lower()
			if own:find(name, 1, true) and not own:find(SOFTWARE, 1, true) then fitting[#fitting + 1] = library end
		end
	end
	return fitting
end

M.Files = Files

return M
