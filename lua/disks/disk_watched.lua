-- From lua/disks/disk.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local disk = require("disks.disk")
local results = require("results")
local watching = require("watching")
local property = require("finding.property")
local property_watched = require("finding.property_watched")
local file = require("files.file")
local file_watched = require("files.file_watched")
local folder = require("folders.folder")
local folder_watched = require("folders.folder_watched")
local plan = require("plans.plan")
local plan_watched = require("plans.plan_watched")

--: Place = OneOf("File.read", "File.read_part", "File.replace", "NewFile.content", "NewFileWriting.write", "Text.text", "TextContains.text", "TextEquals.text", "UnreadText.read", "Writing.write")
--: NeedsPassword_go_on = { does = "disk.NeedsPassword.go_on", on = disk.NeedsPassword, given = watching.RedactedCredentials, result = Optional(results.Result(disk.Opened)) }
--: Volume_find_space = { does = "disk.Volume.find_space", on = disk.Volume, result = Optional(results.Result(disk.Space)) }
--: Volume_open = { does = "disk.Volume.open", on = disk.Volume, result = Optional(results.Result(disk.Opened)) }
--: Volume_close = { does = "disk.Volume.close", on = disk.Volume, result = Optional(results.Result(results.NoValue)) }
--: Disk_plan_division = { does = "disk.Disk.plan_division", on = disk.Disk, given = List(disk.Wanted), result = Optional(results.Result(plan.Plan)) }
--: Disk_take_out = { does = "disk.Disk.take_out", on = disk.Disk, result = Optional(results.Result(results.NoValue)) }
--: Disks_list = { does = "disk.Disks.list", on = disk.Disks, result = Optional(results.Result(List(disk.Disk))) }
--: Disks_follow = { does = "disk.Disks.follow", on = disk.Disks, heard = Optional(watching.SubscriptionEvent(List(disk.Disk))) }
--: Disks_add_image = { does = "disk.Disks.add_image", on = disk.Disks, given = String, result = Optional(results.Result(String)) }
--: Call = OneOf(NeedsPassword_go_on, Volume_find_space, Volume_open, Volume_close, Disk_plan_division, Disk_take_out, Disks_list, Disks_follow, Disks_add_image, property_watched.Call, file_watched.Writing_write, file_watched.Writing_finish, file_watched.Writing_cancel, file_watched.File_read, file_watched.File_read_part, file_watched.File_replace, file_watched.File_replace_in_pieces, file_watched.File_set_is_program, file_watched.File_set_changed_at, file_watched.File_delete_everywhere, file_watched.File_list_properties, file_watched.File_set_property, file_watched.File_add_another_property, file_watched.File_remove_property, folder_watched.NewFileWriting_write, folder_watched.NewFileWriting_finish, folder_watched.NewFileWriting_cancel, folder_watched.PlacedFile_remove, folder_watched.PlacedFile_rename, folder_watched.PlacedFile_move_to, folder_watched.PlacedFile_make_separate, folder_watched.Folder_list, folder_watched.Folder_find_one, folder_watched.Folder_add_file, folder_watched.Folder_add_file_in_pieces, folder_watched.Folder_add_same_file, folder_watched.Folder_add_folder, folder_watched.Folder_add_link, folder_watched.Folder_follow_changes, folder_watched.Subfolder_remove_if_empty, folder_watched.Subfolder_rename, folder_watched.Subfolder_move_to, folder_watched.Subfolder_list, folder_watched.Subfolder_find_one, folder_watched.Subfolder_add_file, folder_watched.Subfolder_add_file_in_pieces, folder_watched.Subfolder_add_same_file, folder_watched.Subfolder_add_folder, folder_watched.Subfolder_add_link, folder_watched.Subfolder_follow_changes, folder_watched.Link_remove, folder_watched.OtherEntry_remove, folder_watched.SubfolderOnlyFields_remove_if_empty, folder_watched.SubfolderOnlyFields_rename, folder_watched.SubfolderOnlyFields_move_to, plan_watched.Plan_carry_out, plan_watched.Plan_discard, plan_watched.Snapshot_plan_return)
--: Watcher = { began = watching.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { NeedsPassword = Optional(Function({ disk.NeedsPassword }, {})), Volume = Optional(Function({ disk.Volume }, {})), Disk = Optional(Function({ disk.Disk }, {})), Disks = Optional(Function({ disk.Disks }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})), Writing = Optional(Function({ file.Writing }, {})), File = Optional(Function({ file.File }, {})), NewFileWriting = Optional(Function({ folder.NewFileWriting }, {})), PlacedFile = Optional(Function({ folder.PlacedFile }, {})), Folder = Optional(Function({ folder.Folder }, {})), Subfolder = Optional(Function({ folder.Subfolder }, {})), Link = Optional(Function({ folder.Link }, {})), OtherEntry = Optional(Function({ folder.OtherEntry }, {})), SubfolderOnlyFields = Optional(Function({ folder.SubfolderOnlyFields }, {})), Plan = Optional(Function({ plan.Plan }, {})), Snapshot = Optional(Function({ plan.Snapshot }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local NeedsPassword_originals = weak_map() --: is(NeedsPassword_originals, Map(disk.NeedsPassword, disk.NeedsPassword))
local Volume_originals = weak_map() --: is(Volume_originals, Map(disk.Volume, disk.Volume))
local Disk_originals = weak_map() --: is(Disk_originals, Map(disk.Disk, disk.Disk))
local Disks_originals = weak_map() --: is(Disks_originals, Map(disk.Disks, disk.Disks))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function property_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(property_watched.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function property_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(property_watched.Visitor)
	return { UnreadText = visitor.UnreadText }
end

local function file_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(file_watched.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function file_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(file_watched.Visitor)
	return { UnreadText = visitor.UnreadText, Writing = visitor.Writing, File = visitor.File }
end

local function folder_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(folder_watched.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function folder_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(folder_watched.Visitor)
	return { UnreadText = visitor.UnreadText, Writing = visitor.Writing, File = visitor.File, NewFileWriting = visitor.NewFileWriting, PlacedFile = visitor.PlacedFile, Folder = visitor.Folder, Subfolder = visitor.Subfolder, Link = visitor.Link, OtherEntry = visitor.OtherEntry, SubfolderOnlyFields = visitor.SubfolderOnlyFields }
end
local function walk_folder_Folder(value, visitor)
	--: is(value, folder.Folder)
	--: is(visitor, Visitor)
	--: returns()
	folder_watched.walks.Folder(value, folder_visitor(visitor))
end
local function kind_folder_Folder(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(folder.Folder, folder.Folder))
	return folder_watched.kinds.Folder(folder_watcher(watcher))
end

local function plan_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(plan_watched.Watcher)
	return { began = watcher.began }
end
local function plan_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(plan_watched.Visitor)
	return { Plan = visitor.Plan, Snapshot = visitor.Snapshot }
end
local function walk_plan_Plan(value, visitor)
	--: is(value, plan.Plan)
	--: is(visitor, Visitor)
	--: returns()
	plan_watched.walks.Plan(value, plan_visitor(visitor))
end
local function kind_plan_Plan(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(plan.Plan, plan.Plan))
	return plan_watched.kinds.Plan(plan_watcher(watcher))
end

function kinds.Space(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(disk.Space, disk.Space))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Space(value)
	--: is(value, disk.Space)
	--: returns(String)
	return watching.fields("Space", watching.field("total_bytes", watching.number_text(value.total_bytes)) .. watching.field("free_bytes", watching.number_text(value.free_bytes)))
end

function kinds.IsOpen(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(disk.IsOpen, disk.IsOpen))
	local function unwrap(value)
		--: is(value, disk.IsOpen)
		--: returns(disk.IsOpen)
		return { discriminator = "open", folder = kind_folder_Folder(watcher).unwrap(value.folder), place = value.place }
	end
	local function wrap(value)
		--: is(value, disk.IsOpen)
		--: returns(disk.IsOpen)
		return {
			discriminator = "open",
			folder = kind_folder_Folder(watcher).wrap(value.folder),
			place = value.place,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.IsOpen(value)
	--: is(value, disk.IsOpen)
	--: returns(String)
	return watching.fields("IsOpen", watching.field("folder", folder_watched.texts.Folder(value.folder)) .. watching.field("place", watching.optional_text(watching.quoted)(value.place)))
end
function walks.IsOpen(value, visitor)
	--: is(value, disk.IsOpen)
	--: is(visitor, Visitor)
	--: returns()
	walk_folder_Folder(value.folder, visitor)
end

function kinds.NeedsPassword(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(disk.NeedsPassword, disk.NeedsPassword))
	local function unwrap(value)
		--: is(value, disk.NeedsPassword)
		--: returns(disk.NeedsPassword)
		return NeedsPassword_originals[value] or value
	end
	local function wrap(value)
		--: is(value, disk.NeedsPassword)
		--: returns(disk.NeedsPassword)
		local own_go_on = value.go_on
		local kept = {} --: is(kept, List(disk.NeedsPassword))
		local function on() return kept[1] or value end
		local wrapped = {
			discriminator = "needs password",
			is_first = value.is_first,
			go_on = function(given, told)
			local given_noted = watching.login.create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_go_on(watching.login.unwrap(given), own_told) end, kinds.Opened(watcher), watcher.began, function(result)
				local call = { does = "disk.NeedsPassword.go_on", on = on(), given = given_noted, result = result } --: is(call, NeedsPassword_go_on)
				return call
			end)(told)
		end,
		} --: is(wrapped, disk.NeedsPassword)
		kept[1] = wrapped
		NeedsPassword_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.NeedsPassword(value)
	--: is(value, disk.NeedsPassword)
	--: returns(String)
	return watching.fields("NeedsPassword", watching.field("is_first", watching.boolean_text(value.is_first)))
end
function walks.NeedsPassword(value, visitor)
	--: is(value, disk.NeedsPassword)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.NeedsPassword
	if take then take(value) end
end

function kinds.Opened(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(disk.Opened, disk.Opened))
	local function unwrap(value)
		--: is(value, disk.Opened)
		--: returns(disk.Opened)
		if value.discriminator == "open" then return kinds.IsOpen(watcher).unwrap(value)
		else return kinds.NeedsPassword(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, disk.Opened)
		--: returns(disk.Opened)
		if value.discriminator == "open" then return kinds.IsOpen(watcher).wrap(value)
		else return kinds.NeedsPassword(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Opened(value)
	--: is(value, disk.Opened)
	--: returns(String)
		if value.discriminator == "open" then return texts.IsOpen(value)
		else return texts.NeedsPassword(value) end
end
function walks.Opened(value, visitor)
	--: is(value, disk.Opened)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "open" then walks.IsOpen(value, visitor)
		else walks.NeedsPassword(value, visitor) end
end

function kinds.Volume(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(disk.Volume, disk.Volume))
	local function unwrap(value)
		--: is(value, disk.Volume)
		--: returns(disk.Volume)
		return Volume_originals[value] or value
	end
	local function wrap(value)
		--: is(value, disk.Volume)
		--: returns(disk.Volume)
		local own_find_space = value.find_space
		local own_open = value.open
		local own_close = value.close
		local kept = {} --: is(kept, List(disk.Volume))
		local function on() return kept[1] or value end
		local wrapped = {
			id = value.id,
			label = value.label,
			format = value.format,
			is_encrypted = value.is_encrypted,
			is_locked = value.is_locked,
			size_bytes = value.size_bytes,
			place = value.place,
			folder = watching.optional(kind_folder_Folder(watcher)).wrap(value.folder),
			find_space = own_find_space and watching.wrap_async_function(own_find_space, kinds.Space(watcher), watcher.began, function(result)
				local call = { does = "disk.Volume.find_space", on = on(), result = result } --: is(call, Volume_find_space)
				return call
			end) or nil,
			open = own_open and watching.wrap_async_function(own_open, kinds.Opened(watcher), watcher.began, function(result)
				local call = { does = "disk.Volume.open", on = on(), result = result } --: is(call, Volume_open)
				return call
			end) or nil,
			close = own_close and watching.wrap_async_function(own_close, watching.no_value, watcher.began, function(result)
				local call = { does = "disk.Volume.close", on = on(), result = result } --: is(call, Volume_close)
				return call
			end) or nil,
		} --: is(wrapped, disk.Volume)
		kept[1] = wrapped
		Volume_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Volume(value)
	--: is(value, disk.Volume)
	--: returns(String)
	return watching.fields("Volume", watching.field("id", watching.quoted(value.id)) .. watching.field("label", watching.optional_text(watching.quoted)(value.label)) .. watching.field("format", watching.optional_text(watching.quoted)(value.format)) .. watching.field("is_encrypted", watching.boolean_text(value.is_encrypted)) .. watching.field("is_locked", watching.boolean_text(value.is_locked)) .. watching.field("size_bytes", watching.number_text(value.size_bytes)) .. watching.field("place", watching.optional_text(watching.quoted)(value.place)) .. watching.field("folder", watching.optional_text(folder_watched.texts.Folder)(value.folder)))
end
function walks.Volume(value, visitor)
	--: is(value, disk.Volume)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Volume
	if take then take(value) end
	watching.walk_optional(walk_folder_Folder)(value.folder, visitor)
end

function kinds.Wanted(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(disk.Wanted, disk.Wanted))
	local function unwrap(value)
		--: is(value, disk.Wanted)
		--: returns(disk.Wanted)
		return { size_bytes = value.size_bytes, label = value.label, format = value.format, keeps = watching.optional(kinds.Volume(watcher)).unwrap(value.keeps) }
	end
	local function wrap(value)
		--: is(value, disk.Wanted)
		--: returns(disk.Wanted)
		return {
			size_bytes = value.size_bytes,
			label = value.label,
			format = value.format,
			keeps = watching.optional(kinds.Volume(watcher)).wrap(value.keeps),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Wanted(value)
	--: is(value, disk.Wanted)
	--: returns(String)
	return watching.fields("Wanted", watching.field("size_bytes", watching.optional_text(watching.number_text)(value.size_bytes)) .. watching.field("label", watching.optional_text(watching.quoted)(value.label)) .. watching.field("format", watching.optional_text(watching.quoted)(value.format)) .. watching.field("keeps", watching.optional_text(texts.Volume)(value.keeps)))
end
function walks.Wanted(value, visitor)
	--: is(value, disk.Wanted)
	--: is(visitor, Visitor)
	--: returns()
	watching.walk_optional(walks.Volume)(value.keeps, visitor)
end

function kinds.Kind(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(disk.Kind, disk.Kind))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Kind(value)
	--: is(value, disk.Kind)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.Disk(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(disk.Disk, disk.Disk))
	local function unwrap(value)
		--: is(value, disk.Disk)
		--: returns(disk.Disk)
		return Disk_originals[value] or value
	end
	local function wrap(value)
		--: is(value, disk.Disk)
		--: returns(disk.Disk)
		local own_plan_division = value.plan_division
		local own_take_out = value.take_out
		local kept = {} --: is(kept, List(disk.Disk))
		local function on() return kept[1] or value end
		local wrapped = {
			id = value.id,
			name = value.name,
			kind = value.kind,
			size_bytes = value.size_bytes,
			is_removable = value.is_removable,
			volumes = watching.list(kinds.Volume(watcher)).wrap(value.volumes),
			plan_division = own_plan_division and function(given, told)
			local given_noted = watching.list(kinds.Wanted(watcher)).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_plan_division(watching.list(kinds.Wanted(watcher)).unwrap(given), own_told) end, kind_plan_Plan(watcher), watcher.began, function(result)
				local call = { does = "disk.Disk.plan_division", on = on(), given = given_noted, result = result } --: is(call, Disk_plan_division)
				return call
			end)(told)
		end or nil,
			take_out = own_take_out and watching.wrap_async_function(own_take_out, watching.no_value, watcher.began, function(result)
				local call = { does = "disk.Disk.take_out", on = on(), result = result } --: is(call, Disk_take_out)
				return call
			end) or nil,
		} --: is(wrapped, disk.Disk)
		kept[1] = wrapped
		Disk_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Disk(value)
	--: is(value, disk.Disk)
	--: returns(String)
	return watching.fields("Disk", watching.field("id", watching.quoted(value.id)) .. watching.field("name", watching.quoted(value.name)) .. watching.field("kind", texts.Kind(value.kind)) .. watching.field("size_bytes", watching.number_text(value.size_bytes)) .. watching.field("is_removable", watching.boolean_text(value.is_removable)) .. watching.field("volumes", watching.list_text(texts.Volume)(value.volumes)))
end
function walks.Disk(value, visitor)
	--: is(value, disk.Disk)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Disk
	if take then take(value) end
	watching.walk_list(walks.Volume)(value.volumes, visitor)
end

function kinds.Disks(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(disk.Disks, disk.Disks))
	local function unwrap(value)
		--: is(value, disk.Disks)
		--: returns(disk.Disks)
		return Disks_originals[value] or value
	end
	local function wrap(value)
		--: is(value, disk.Disks)
		--: returns(disk.Disks)
		local own_list = value.list
		local own_follow = value.follow
		local own_add_image = value.add_image
		local kept = {} --: is(kept, List(disk.Disks))
		local function on() return kept[1] or value end
		local wrapped = {
			list = watching.wrap_async_function(own_list, watching.list(kinds.Disk(watcher)), watcher.began, function(result)
				local call = { does = "disk.Disks.list", on = on(), result = result } --: is(call, Disks_list)
				return call
			end),
			follow = own_follow and watching.observe_subscription(own_follow, watching.list(kinds.Disk(watcher)), watcher.began, function(heard)
				local call = { does = "disk.Disks.follow", on = on(), heard = heard } --: is(call, Disks_follow)
				return call
			end) or nil,
			add_image = own_add_image and function(given, told)
			local given_noted = watching.text.create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_add_image(watching.text.unwrap(given), own_told) end, watching.text, watcher.began, function(result)
				local call = { does = "disk.Disks.add_image", on = on(), given = given_noted, result = result } --: is(call, Disks_add_image)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, disk.Disks)
		kept[1] = wrapped
		Disks_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Disks(_)
	--: is(_, disk.Disks)
	--: returns(String)
	return "Disks"
end
function walks.Disks(value, visitor)
	--: is(value, disk.Disks)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Disks
	if take then take(value) end
end

function M.NeedsPassword(value, watcher)
	--: is(value, disk.NeedsPassword)
	--: is(watcher, Watcher)
	--: returns(disk.NeedsPassword)
	return kinds.NeedsPassword(watcher).wrap(value)
end

function M.Volume(value, watcher)
	--: is(value, disk.Volume)
	--: is(watcher, Watcher)
	--: returns(disk.Volume)
	return kinds.Volume(watcher).wrap(value)
end

function M.Disk(value, watcher)
	--: is(value, disk.Disk)
	--: is(watcher, Watcher)
	--: returns(disk.Disk)
	return kinds.Disk(watcher).wrap(value)
end

function M.Disks(value, watcher)
	--: is(value, disk.Disks)
	--: is(watcher, Watcher)
	--: returns(disk.Disks)
	return kinds.Disks(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "property.UnreadText.read" then
		property_watched.visit(call, property_visitor(visitor))
	elseif call.does == "file.Writing.write" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.Writing.finish" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.Writing.cancel" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.read" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.read_part" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.replace" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.replace_in_pieces" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_is_program" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_changed_at" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.delete_everywhere" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.list_properties" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_property" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.add_another_property" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.remove_property" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "folder.NewFileWriting.write" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.NewFileWriting.finish" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.NewFileWriting.cancel" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.PlacedFile.remove" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.PlacedFile.rename" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.PlacedFile.move_to" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.PlacedFile.make_separate" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.list" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.find_one" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_file" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_file_in_pieces" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_same_file" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_folder" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_link" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.follow_changes" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.remove_if_empty" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.rename" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.move_to" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.list" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.find_one" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_file" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_file_in_pieces" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_same_file" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_folder" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_link" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.follow_changes" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Link.remove" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.OtherEntry.remove" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.SubfolderOnlyFields.remove_if_empty" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.SubfolderOnlyFields.rename" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.SubfolderOnlyFields.move_to" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "plan.Plan.carry_out" then
		plan_watched.visit(call, plan_visitor(visitor))
	elseif call.does == "plan.Plan.discard" then
		plan_watched.visit(call, plan_visitor(visitor))
	elseif call.does == "plan.Snapshot.plan_return" then
		plan_watched.visit(call, plan_visitor(visitor))
	elseif call.does == "disk.NeedsPassword.go_on" then
		walks.NeedsPassword(call.on, visitor)
		watching.walk_result(walks.Opened)(call.result, visitor)
	elseif call.does == "disk.Volume.find_space" then
		walks.Volume(call.on, visitor)
	elseif call.does == "disk.Volume.open" then
		walks.Volume(call.on, visitor)
		watching.walk_result(walks.Opened)(call.result, visitor)
	elseif call.does == "disk.Volume.close" then
		walks.Volume(call.on, visitor)
	elseif call.does == "disk.Disk.plan_division" then
		walks.Disk(call.on, visitor)
		watching.walk_list(walks.Wanted)(call.given, visitor)
		watching.walk_result(walk_plan_Plan)(call.result, visitor)
	elseif call.does == "disk.Disk.take_out" then
		walks.Disk(call.on, visitor)
	elseif call.does == "disk.Disks.list" then
		walks.Disks(call.on, visitor)
		watching.walk_result(watching.walk_list(walks.Disk))(call.result, visitor)
	elseif call.does == "disk.Disks.follow" then
		walks.Disks(call.on, visitor)
		watching.walk_heard(watching.walk_list(walks.Disk))(call.heard, visitor)
	else
		walks.Disks(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "property.UnreadText.read" then
		return property_watched.to_text(call)
	elseif call.does == "file.Writing.write" then
		return file_watched.to_text(call)
	elseif call.does == "file.Writing.finish" then
		return file_watched.to_text(call)
	elseif call.does == "file.Writing.cancel" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.read" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.read_part" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.replace" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.replace_in_pieces" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.set_is_program" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.set_changed_at" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.delete_everywhere" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.list_properties" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.set_property" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.add_another_property" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.remove_property" then
		return file_watched.to_text(call)
	elseif call.does == "folder.NewFileWriting.write" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.NewFileWriting.finish" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.NewFileWriting.cancel" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.PlacedFile.remove" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.PlacedFile.rename" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.PlacedFile.move_to" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.PlacedFile.make_separate" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.list" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.find_one" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.add_file" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.add_file_in_pieces" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.add_same_file" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.add_folder" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.add_link" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.follow_changes" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.remove_if_empty" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.rename" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.move_to" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.list" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.find_one" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.add_file" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.add_file_in_pieces" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.add_same_file" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.add_folder" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.add_link" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.follow_changes" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Link.remove" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.OtherEntry.remove" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.SubfolderOnlyFields.remove_if_empty" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.SubfolderOnlyFields.rename" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.SubfolderOnlyFields.move_to" then
		return folder_watched.to_text(call)
	elseif call.does == "plan.Plan.carry_out" then
		return plan_watched.to_text(call)
	elseif call.does == "plan.Plan.discard" then
		return plan_watched.to_text(call)
	elseif call.does == "plan.Snapshot.plan_return" then
		return plan_watched.to_text(call)
	elseif call.does == "disk.NeedsPassword.go_on" then
		return texts.NeedsPassword(call.on) .. ": go_on(" .. watching.login_text(call.given) .. ")" .. watching.result_text(texts.Opened)(call.result)
	elseif call.does == "disk.Volume.find_space" then
		return texts.Volume(call.on) .. ": find_space()" .. watching.result_text(texts.Space)(call.result)
	elseif call.does == "disk.Volume.open" then
		return texts.Volume(call.on) .. ": open()" .. watching.result_text(texts.Opened)(call.result)
	elseif call.does == "disk.Volume.close" then
		return texts.Volume(call.on) .. ": close()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "disk.Disk.plan_division" then
		return texts.Disk(call.on) .. ": plan_division(" .. watching.list_text(texts.Wanted)(call.given) .. ")" .. watching.result_text(plan_watched.texts.Plan)(call.result)
	elseif call.does == "disk.Disk.take_out" then
		return texts.Disk(call.on) .. ": take_out()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "disk.Disks.list" then
		return texts.Disks(call.on) .. ": list()" .. watching.result_text(watching.list_text(texts.Disk))(call.result)
	elseif call.does == "disk.Disks.follow" then
		return texts.Disks(call.on) .. ": follow()" .. watching.heard_text(watching.list_text(texts.Disk))(call.heard)
	else
		return texts.Disks(call.on) .. ": add_image(" .. watching.quoted(call.given) .. ")" .. watching.result_text(watching.quoted)(call.result)
	end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
