-- org.freedesktop.import1.Manager, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.import1.Manager.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local libc = require("c.libc")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.import1.Manager"

--: ImportTarAnswer = { transfer_id = Number, transfer_path = String }
--: ImportTarExAnswer = { transfer_id = Number, transfer_path = String }
--: ImportRawAnswer = { transfer_id = Number, transfer_path = String }
--: ImportRawExAnswer = { transfer_id = Number, transfer_path = String }
--: ImportFileSystemAnswer = { transfer_id = Number, transfer_path = String }
--: ImportFileSystemExAnswer = { transfer_id = Number, transfer_path = String }
--: ExportTarAnswer = { transfer_id = Number, transfer_path = String }
--: ExportTarExAnswer = { transfer_id = Number, transfer_path = String }
--: ExportRawAnswer = { transfer_id = Number, transfer_path = String }
--: ExportRawExAnswer = { transfer_id = Number, transfer_path = String }
--: PullTarAnswer = { transfer_id = Number, transfer_path = String }
--: PullTarExAnswer = { transfer_id = Number, transfer_path = String }
--: PullRawAnswer = { transfer_id = Number, transfer_path = String }
--: PullRawExAnswer = { transfer_id = Number, transfer_path = String }
--: PullOciAnswer = { transfer_id = Number, transfer_path = String }
--: Struct_usssdo = { item1 = Number, item2 = String, item3 = String, item4 = String, item5 = Number, item6 = String }
--: ListTransfersAnswer = { transfers = List(Struct_usssdo) }
--: Struct_ussssdo = { item1 = Number, item2 = String, item3 = String, item4 = String, item5 = String, item6 = Number, item7 = String }
--: ListTransfersExAnswer = { transfers = List(Struct_ussssdo) }
--: Struct_ssssbtttttt = { item1 = String, item2 = String, item3 = String, item4 = String, item5 = Boolean, item6 = wire.Integer64, item7 = wire.Integer64, item8 = wire.Integer64, item9 = wire.Integer64, item10 = wire.Integer64, item11 = wire.Integer64 }
--: ListImagesAnswer = { images = List(Struct_ssssbtttttt) }
--: TransferNewSignal = { transfer_id = Number, transfer_path = String }
--: TransferRemovedSignal = { transfer_id = Number, transfer_path = String, result = String }

local call = {}
local hear = {}
local reading = {}

function reading.SusssdoE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_usssdo)
	from:struct()
	local struct = { item1 = from:u(), item2 = from:s(), item3 = from:s(), item4 = from:s(), item5 = from:d(), item6 = from:o() }
	--: is(struct, Struct_usssdo)
	return struct
end

function reading.aSusssdoE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_usssdo))
	local list = wire.items(from, 8, reading.SusssdoE)
	--: is(list, List(Struct_usssdo))
	return list
end

function reading.SussssdoE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_ussssdo)
	from:struct()
	local struct = { item1 = from:u(), item2 = from:s(), item3 = from:s(), item4 = from:s(), item5 = from:s(), item6 = from:d(), item7 = from:o() }
	--: is(struct, Struct_ussssdo)
	return struct
end

function reading.aSussssdoE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_ussssdo))
	local list = wire.items(from, 8, reading.SussssdoE)
	--: is(list, List(Struct_ussssdo))
	return list
end

function reading.SssssbttttttE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_ssssbtttttt)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:s(), item3 = from:s(), item4 = from:s(), item5 = from:b(), item6 = from:t(), item7 = from:t(), item8 = from:t(), item9 = from:t(), item10 = from:t(), item11 = from:t() }
	--: is(struct, Struct_ssssbtttttt)
	return struct
end

function reading.aSssssbttttttE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_ssssbtttttt))
	local list = wire.items(from, 8, reading.SssssbttttttE)
	--: is(list, List(Struct_ssssbtttttt))
	return list
end

function call.ImportTar(object, fd, local_name, force, read_only, options, done)
	--: is(object, services.ObjectProxy)
	--: is(fd, libc.Descriptor)
	--: is(local_name, String)
	--: is(force, Boolean)
	--: is(read_only, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ImportTarAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ImportTar", signature = "hsbb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:h(fd)
		to:s(local_name)
		to:b(force)
		to:b(read_only)
	end }, "uo", function(from)
		--: is(from, wire.Reader)
		local all = { transfer_id = from:u(), transfer_path = from:o() }
		--: is(all, ImportTarAnswer)
		return all
	end, done)
end

function call.ImportTarEx(object, fd, local_name, class, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(fd, libc.Descriptor)
	--: is(local_name, String)
	--: is(class, String)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ImportTarExAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ImportTarEx", signature = "hsst", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:h(fd)
		to:s(local_name)
		to:s(class)
		to:t(flags)
	end }, "uo", function(from)
		--: is(from, wire.Reader)
		local all = { transfer_id = from:u(), transfer_path = from:o() }
		--: is(all, ImportTarExAnswer)
		return all
	end, done)
end

function call.ImportRaw(object, fd, local_name, force, read_only, options, done)
	--: is(object, services.ObjectProxy)
	--: is(fd, libc.Descriptor)
	--: is(local_name, String)
	--: is(force, Boolean)
	--: is(read_only, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ImportRawAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ImportRaw", signature = "hsbb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:h(fd)
		to:s(local_name)
		to:b(force)
		to:b(read_only)
	end }, "uo", function(from)
		--: is(from, wire.Reader)
		local all = { transfer_id = from:u(), transfer_path = from:o() }
		--: is(all, ImportRawAnswer)
		return all
	end, done)
end

function call.ImportRawEx(object, fd, local_name, class, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(fd, libc.Descriptor)
	--: is(local_name, String)
	--: is(class, String)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ImportRawExAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ImportRawEx", signature = "hsst", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:h(fd)
		to:s(local_name)
		to:s(class)
		to:t(flags)
	end }, "uo", function(from)
		--: is(from, wire.Reader)
		local all = { transfer_id = from:u(), transfer_path = from:o() }
		--: is(all, ImportRawExAnswer)
		return all
	end, done)
end

function call.ImportFileSystem(object, fd, local_name, force, read_only, options, done)
	--: is(object, services.ObjectProxy)
	--: is(fd, libc.Descriptor)
	--: is(local_name, String)
	--: is(force, Boolean)
	--: is(read_only, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ImportFileSystemAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ImportFileSystem", signature = "hsbb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:h(fd)
		to:s(local_name)
		to:b(force)
		to:b(read_only)
	end }, "uo", function(from)
		--: is(from, wire.Reader)
		local all = { transfer_id = from:u(), transfer_path = from:o() }
		--: is(all, ImportFileSystemAnswer)
		return all
	end, done)
end

function call.ImportFileSystemEx(object, fd, local_name, class, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(fd, libc.Descriptor)
	--: is(local_name, String)
	--: is(class, String)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ImportFileSystemExAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ImportFileSystemEx", signature = "hsst", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:h(fd)
		to:s(local_name)
		to:s(class)
		to:t(flags)
	end }, "uo", function(from)
		--: is(from, wire.Reader)
		local all = { transfer_id = from:u(), transfer_path = from:o() }
		--: is(all, ImportFileSystemExAnswer)
		return all
	end, done)
end

function call.ExportTar(object, local_name, fd, format, options, done)
	--: is(object, services.ObjectProxy)
	--: is(local_name, String)
	--: is(fd, libc.Descriptor)
	--: is(format, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ExportTarAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ExportTar", signature = "shs", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(local_name)
		to:h(fd)
		to:s(format)
	end }, "uo", function(from)
		--: is(from, wire.Reader)
		local all = { transfer_id = from:u(), transfer_path = from:o() }
		--: is(all, ExportTarAnswer)
		return all
	end, done)
end

function call.ExportTarEx(object, local_name, class, fd, format, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(local_name, String)
	--: is(class, String)
	--: is(fd, libc.Descriptor)
	--: is(format, String)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ExportTarExAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ExportTarEx", signature = "sshst", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(local_name)
		to:s(class)
		to:h(fd)
		to:s(format)
		to:t(flags)
	end }, "uo", function(from)
		--: is(from, wire.Reader)
		local all = { transfer_id = from:u(), transfer_path = from:o() }
		--: is(all, ExportTarExAnswer)
		return all
	end, done)
end

function call.ExportRaw(object, local_name, fd, format, options, done)
	--: is(object, services.ObjectProxy)
	--: is(local_name, String)
	--: is(fd, libc.Descriptor)
	--: is(format, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ExportRawAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ExportRaw", signature = "shs", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(local_name)
		to:h(fd)
		to:s(format)
	end }, "uo", function(from)
		--: is(from, wire.Reader)
		local all = { transfer_id = from:u(), transfer_path = from:o() }
		--: is(all, ExportRawAnswer)
		return all
	end, done)
end

function call.ExportRawEx(object, local_name, class, fd, format, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(local_name, String)
	--: is(class, String)
	--: is(fd, libc.Descriptor)
	--: is(format, String)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ExportRawExAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ExportRawEx", signature = "sshst", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(local_name)
		to:s(class)
		to:h(fd)
		to:s(format)
		to:t(flags)
	end }, "uo", function(from)
		--: is(from, wire.Reader)
		local all = { transfer_id = from:u(), transfer_path = from:o() }
		--: is(all, ExportRawExAnswer)
		return all
	end, done)
end

function call.PullTar(object, url, local_name, verify_mode, force, options, done)
	--: is(object, services.ObjectProxy)
	--: is(url, String)
	--: is(local_name, String)
	--: is(verify_mode, String)
	--: is(force, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(PullTarAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "PullTar", signature = "sssb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(url)
		to:s(local_name)
		to:s(verify_mode)
		to:b(force)
	end }, "uo", function(from)
		--: is(from, wire.Reader)
		local all = { transfer_id = from:u(), transfer_path = from:o() }
		--: is(all, PullTarAnswer)
		return all
	end, done)
end

function call.PullTarEx(object, url, local_name, class, verify_mode, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(url, String)
	--: is(local_name, String)
	--: is(class, String)
	--: is(verify_mode, String)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(PullTarExAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "PullTarEx", signature = "sssst", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(url)
		to:s(local_name)
		to:s(class)
		to:s(verify_mode)
		to:t(flags)
	end }, "uo", function(from)
		--: is(from, wire.Reader)
		local all = { transfer_id = from:u(), transfer_path = from:o() }
		--: is(all, PullTarExAnswer)
		return all
	end, done)
end

function call.PullRaw(object, url, local_name, verify_mode, force, options, done)
	--: is(object, services.ObjectProxy)
	--: is(url, String)
	--: is(local_name, String)
	--: is(verify_mode, String)
	--: is(force, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(PullRawAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "PullRaw", signature = "sssb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(url)
		to:s(local_name)
		to:s(verify_mode)
		to:b(force)
	end }, "uo", function(from)
		--: is(from, wire.Reader)
		local all = { transfer_id = from:u(), transfer_path = from:o() }
		--: is(all, PullRawAnswer)
		return all
	end, done)
end

function call.PullRawEx(object, url, local_name, class, verify_mode, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(url, String)
	--: is(local_name, String)
	--: is(class, String)
	--: is(verify_mode, String)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(PullRawExAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "PullRawEx", signature = "sssst", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(url)
		to:s(local_name)
		to:s(class)
		to:s(verify_mode)
		to:t(flags)
	end }, "uo", function(from)
		--: is(from, wire.Reader)
		local all = { transfer_id = from:u(), transfer_path = from:o() }
		--: is(all, PullRawExAnswer)
		return all
	end, done)
end

function call.PullOci(object, ref, local_name, class, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(ref, String)
	--: is(local_name, String)
	--: is(class, String)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(PullOciAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "PullOci", signature = "ssst", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(ref)
		to:s(local_name)
		to:s(class)
		to:t(flags)
	end }, "uo", function(from)
		--: is(from, wire.Reader)
		local all = { transfer_id = from:u(), transfer_path = from:o() }
		--: is(all, PullOciAnswer)
		return all
	end, done)
end

function call.ListTransfers(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListTransfersAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ListTransfers", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a(usssdo)", function(from)
		--: is(from, wire.Reader)
		local all = { transfers = reading.aSusssdoE(from) }
		--: is(all, ListTransfersAnswer)
		return all
	end, done)
end

function call.ListTransfersEx(object, class, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(class, String)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListTransfersExAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ListTransfersEx", signature = "st", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(class)
		to:t(flags)
	end }, "a(ussssdo)", function(from)
		--: is(from, wire.Reader)
		local all = { transfers = reading.aSussssdoE(from) }
		--: is(all, ListTransfersExAnswer)
		return all
	end, done)
end

function call.CancelTransfer(object, transfer_id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(transfer_id, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CancelTransfer", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(transfer_id)
	end }, "", calls.read_empty_reply, done)
end

function call.ListImages(object, class, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(class, String)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListImagesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ListImages", signature = "st", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(class)
		to:t(flags)
	end }, "a(ssssbtttttt)", function(from)
		--: is(from, wire.Reader)
		local all = { images = reading.aSssssbttttttE(from) }
		--: is(all, ListImagesAnswer)
		return all
	end, done)
end

function hear.TransferNew(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(TransferNewSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "TransferNew", "uo", function(from)
		--: is(from, wire.Reader)
		local all = { transfer_id = from:u(), transfer_path = from:o() }
		--: is(all, TransferNewSignal)
		return all
	end, heard)
end

function hear.TransferRemoved(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(TransferRemovedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "TransferRemoved", "uos", function(from)
		--: is(from, wire.Reader)
		local all = { transfer_id = from:u(), transfer_path = from:o(), result = from:s() }
		--: is(all, TransferRemovedSignal)
		return all
	end, heard)
end

return { call = call, hear = hear, NAME = NAME }
