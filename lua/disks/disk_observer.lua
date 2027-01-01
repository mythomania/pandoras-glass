-- From lua/disks/disk.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local disk = require("disks.disk")
local results = require("results")
local call_observer = require("call_observer")
local change_plan = require("change_plans.change_plan")
local change_plan_observer = require("change_plans.change_plan_observer")
local property = require("search.property")
local property_observer = require("search.property_observer")
local file = require("files.file")
local file_observer = require("files.file_observer")
local folder = require("folders.folder")
local folder_observer = require("folders.folder_observer")

--: Place = OneOf("File.read", "File.read_part", "File.replace", "FileContentWriter.write", "NewFile.content", "NewFileWriter.write", "TextContains.text", "TextEquals.text", "TextProperty.text", "UnreadText.read")
--: NeedsPassword_go_on = { does = "disk.NeedsPassword.go_on", on = disk.NeedsPassword, given = call_observer.RedactedCredentials, result = Optional(results.Result(disk.Opened)) }
--: Volume_find_space = { does = "disk.Volume.find_space", on = disk.Volume, result = Optional(results.Result(disk.Space)) }
--: Volume_open = { does = "disk.Volume.open", on = disk.Volume, result = Optional(results.Result(disk.Opened)) }
--: Volume_close = { does = "disk.Volume.close", on = disk.Volume, result = Optional(results.Result(results.NoValue)) }
--: Disk_plan_division = { does = "disk.Disk.plan_division", on = disk.Disk, given = List(disk.Wanted), result = Optional(results.Result(change_plan.ChangePlan)) }
--: Disk_take_out = { does = "disk.Disk.take_out", on = disk.Disk, result = Optional(results.Result(results.NoValue)) }
--: Disks_list = { does = "disk.Disks.list", on = disk.Disks, result = Optional(results.Result(List(disk.Disk))) }
--: Disks_follow = { does = "disk.Disks.follow", on = disk.Disks, heard = Optional(call_observer.SubscriptionEvent(List(disk.Disk))) }
--: Disks_add_image = { does = "disk.Disks.add_image", on = disk.Disks, given = String, result = Optional(results.Result(String)) }
--: Call = OneOf(NeedsPassword_go_on, Volume_find_space, Volume_open, Volume_close, Disk_plan_division, Disk_take_out, Disks_list, Disks_follow, Disks_add_image, change_plan_observer.ChangePlan_apply_changes, change_plan_observer.ChangePlan_discard, change_plan_observer.RestorableState_plan_restore, property_observer.Call, file_observer.FileContentWriter_write, file_observer.FileContentWriter_finish, file_observer.FileContentWriter_cancel, file_observer.File_read, file_observer.File_read_part, file_observer.File_replace, file_observer.File_replace_in_chunks, file_observer.File_set_is_program, file_observer.File_set_changed_at, file_observer.File_delete_everywhere, file_observer.File_list_properties, file_observer.File_set_property, file_observer.File_add_another_property, file_observer.File_remove_property, folder_observer.NewFileWriter_write, folder_observer.NewFileWriter_finish, folder_observer.NewFileWriter_cancel, folder_observer.FileEntry_remove, folder_observer.FileEntry_rename, folder_observer.FileEntry_move_to, folder_observer.FileEntry_break_hard_link, folder_observer.Folder_list, folder_observer.Folder_find_entry_by_name, folder_observer.Folder_add_file, folder_observer.Folder_add_file_in_chunks, folder_observer.Folder_add_hard_link, folder_observer.Folder_add_folder, folder_observer.Folder_add_link, folder_observer.Folder_subscribe_to_changes, folder_observer.Subfolder_remove_if_empty, folder_observer.Subfolder_rename, folder_observer.Subfolder_move_to, folder_observer.Subfolder_list, folder_observer.Subfolder_find_entry_by_name, folder_observer.Subfolder_add_file, folder_observer.Subfolder_add_file_in_chunks, folder_observer.Subfolder_add_hard_link, folder_observer.Subfolder_add_folder, folder_observer.Subfolder_add_link, folder_observer.Subfolder_subscribe_to_changes, folder_observer.Link_remove, folder_observer.OtherEntry_remove, folder_observer.SubfolderOnlyFields_remove_if_empty, folder_observer.SubfolderOnlyFields_rename, folder_observer.SubfolderOnlyFields_move_to)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { NeedsPassword = Optional(Function({ disk.NeedsPassword }, {})), Volume = Optional(Function({ disk.Volume }, {})), Disk = Optional(Function({ disk.Disk }, {})), Disks = Optional(Function({ disk.Disks }, {})), ChangePlan = Optional(Function({ change_plan.ChangePlan }, {})), RestorableState = Optional(Function({ change_plan.RestorableState }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})), FileContentWriter = Optional(Function({ file.FileContentWriter }, {})), File = Optional(Function({ file.File }, {})), NewFileWriter = Optional(Function({ folder.NewFileWriter }, {})), FileEntry = Optional(Function({ folder.FileEntry }, {})), Folder = Optional(Function({ folder.Folder }, {})), Subfolder = Optional(Function({ folder.Subfolder }, {})), Link = Optional(Function({ folder.Link }, {})), OtherEntry = Optional(Function({ folder.OtherEntry }, {})), SubfolderOnlyFields = Optional(Function({ folder.SubfolderOnlyFields }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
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

local function change_plan_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(change_plan_observer.Watcher)
	return { began = watcher.began }
end
local function change_plan_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(change_plan_observer.Visitor)
	return { ChangePlan = visitor.ChangePlan, RestorableState = visitor.RestorableState }
end
local function walk_change_plan_ChangePlan(value, visitor)
	--: is(value, change_plan.ChangePlan)
	--: is(visitor, Visitor)
	--: returns()
	change_plan_observer.walks.ChangePlan(value, change_plan_visitor(visitor))
end
local function kind_change_plan_ChangePlan(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(change_plan.ChangePlan, change_plan.ChangePlan))
	return change_plan_observer.kinds.ChangePlan(change_plan_watcher(watcher))
end

local function property_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(property_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function property_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(property_observer.Visitor)
	return { UnreadText = visitor.UnreadText }
end

local function file_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(file_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function file_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(file_observer.Visitor)
	return { UnreadText = visitor.UnreadText, FileContentWriter = visitor.FileContentWriter, File = visitor.File }
end

local function folder_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(folder_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function folder_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(folder_observer.Visitor)
	return { UnreadText = visitor.UnreadText, FileContentWriter = visitor.FileContentWriter, File = visitor.File, NewFileWriter = visitor.NewFileWriter, FileEntry = visitor.FileEntry, Folder = visitor.Folder, Subfolder = visitor.Subfolder, Link = visitor.Link, OtherEntry = visitor.OtherEntry, SubfolderOnlyFields = visitor.SubfolderOnlyFields }
end
local function walk_folder_Folder(value, visitor)
	--: is(value, folder.Folder)
	--: is(visitor, Visitor)
	--: returns()
	folder_observer.walks.Folder(value, folder_visitor(visitor))
end
local function kind_folder_Folder(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(folder.Folder, folder.Folder))
	return folder_observer.kinds.Folder(folder_watcher(watcher))
end

function kinds.Space(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(disk.Space, disk.Space))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Space(value)
	--: is(value, disk.Space)
	--: returns(String)
	return call_observer.format_record("Space", call_observer.format_field("total_bytes", call_observer.text_from_number(value.total_bytes)) .. call_observer.format_field("free_bytes", call_observer.text_from_number(value.free_bytes)))
end

function kinds.IsOpen(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(disk.IsOpen, disk.IsOpen))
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
	return call_observer.format_record("IsOpen", call_observer.format_field("folder", folder_observer.texts.Folder(value.folder)) .. call_observer.format_field("place", call_observer.create_optional_formatter(call_observer.quote_text)(value.place)))
end
function walks.IsOpen(value, visitor)
	--: is(value, disk.IsOpen)
	--: is(visitor, Visitor)
	--: returns()
	walk_folder_Folder(value.folder, visitor)
end

function kinds.NeedsPassword(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(disk.NeedsPassword, disk.NeedsPassword))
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
			local given_noted = call_observer.credentials_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_go_on(call_observer.credentials_wrapper.unwrap(given), own_told) end, kinds.Opened(watcher), watcher.began, function(result)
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
	return call_observer.format_record("NeedsPassword", call_observer.format_field("is_first", call_observer.text_from_boolean(value.is_first)))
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
	--: returns(call_observer.ValueWrapper(disk.Opened, disk.Opened))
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
	--: returns(call_observer.ValueWrapper(disk.Volume, disk.Volume))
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
			folder = call_observer.create_optional_wrapper(kind_folder_Folder(watcher)).wrap(value.folder),
			find_space = own_find_space and call_observer.wrap_async_function(own_find_space, kinds.Space(watcher), watcher.began, function(result)
				local call = { does = "disk.Volume.find_space", on = on(), result = result } --: is(call, Volume_find_space)
				return call
			end) or nil,
			open = own_open and call_observer.wrap_async_function(own_open, kinds.Opened(watcher), watcher.began, function(result)
				local call = { does = "disk.Volume.open", on = on(), result = result } --: is(call, Volume_open)
				return call
			end) or nil,
			close = own_close and call_observer.wrap_async_function(own_close, call_observer.no_value_wrapper, watcher.began, function(result)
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
	return call_observer.format_record("Volume", call_observer.format_field("id", call_observer.quote_text(value.id)) .. call_observer.format_field("label", call_observer.create_optional_formatter(call_observer.quote_text)(value.label)) .. call_observer.format_field("format", call_observer.create_optional_formatter(call_observer.quote_text)(value.format)) .. call_observer.format_field("is_encrypted", call_observer.text_from_boolean(value.is_encrypted)) .. call_observer.format_field("is_locked", call_observer.text_from_boolean(value.is_locked)) .. call_observer.format_field("size_bytes", call_observer.text_from_number(value.size_bytes)) .. call_observer.format_field("place", call_observer.create_optional_formatter(call_observer.quote_text)(value.place)) .. call_observer.format_field("folder", call_observer.create_optional_formatter(folder_observer.texts.Folder)(value.folder)))
end
function walks.Volume(value, visitor)
	--: is(value, disk.Volume)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Volume
	if take then take(value) end
	call_observer.walk_optional(walk_folder_Folder)(value.folder, visitor)
end

function kinds.Wanted(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(disk.Wanted, disk.Wanted))
	local function unwrap(value)
		--: is(value, disk.Wanted)
		--: returns(disk.Wanted)
		return { size_bytes = value.size_bytes, label = value.label, format = value.format, keeps = call_observer.create_optional_wrapper(kinds.Volume(watcher)).unwrap(value.keeps) }
	end
	local function wrap(value)
		--: is(value, disk.Wanted)
		--: returns(disk.Wanted)
		return {
			size_bytes = value.size_bytes,
			label = value.label,
			format = value.format,
			keeps = call_observer.create_optional_wrapper(kinds.Volume(watcher)).wrap(value.keeps),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Wanted(value)
	--: is(value, disk.Wanted)
	--: returns(String)
	return call_observer.format_record("Wanted", call_observer.format_field("size_bytes", call_observer.create_optional_formatter(call_observer.text_from_number)(value.size_bytes)) .. call_observer.format_field("label", call_observer.create_optional_formatter(call_observer.quote_text)(value.label)) .. call_observer.format_field("format", call_observer.create_optional_formatter(call_observer.quote_text)(value.format)) .. call_observer.format_field("keeps", call_observer.create_optional_formatter(texts.Volume)(value.keeps)))
end
function walks.Wanted(value, visitor)
	--: is(value, disk.Wanted)
	--: is(visitor, Visitor)
	--: returns()
	call_observer.walk_optional(walks.Volume)(value.keeps, visitor)
end

function kinds.Kind(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(disk.Kind, disk.Kind))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Kind(value)
	--: is(value, disk.Kind)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Disk(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(disk.Disk, disk.Disk))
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
			volumes = call_observer.create_list_wrapper(kinds.Volume(watcher)).wrap(value.volumes),
			plan_division = own_plan_division and function(given, told)
			local given_noted = call_observer.create_list_wrapper(kinds.Wanted(watcher)).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_plan_division(call_observer.create_list_wrapper(kinds.Wanted(watcher)).unwrap(given), own_told) end, kind_change_plan_ChangePlan(watcher), watcher.began, function(result)
				local call = { does = "disk.Disk.plan_division", on = on(), given = given_noted, result = result } --: is(call, Disk_plan_division)
				return call
			end)(told)
		end or nil,
			take_out = own_take_out and call_observer.wrap_async_function(own_take_out, call_observer.no_value_wrapper, watcher.began, function(result)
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
	return call_observer.format_record("Disk", call_observer.format_field("id", call_observer.quote_text(value.id)) .. call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("kind", texts.Kind(value.kind)) .. call_observer.format_field("size_bytes", call_observer.text_from_number(value.size_bytes)) .. call_observer.format_field("is_removable", call_observer.text_from_boolean(value.is_removable)) .. call_observer.format_field("volumes", call_observer.create_list_formatter(texts.Volume)(value.volumes)))
end
function walks.Disk(value, visitor)
	--: is(value, disk.Disk)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Disk
	if take then take(value) end
	call_observer.walk_list(walks.Volume)(value.volumes, visitor)
end

function kinds.Disks(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(disk.Disks, disk.Disks))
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
			list = call_observer.wrap_async_function(own_list, call_observer.create_list_wrapper(kinds.Disk(watcher)), watcher.began, function(result)
				local call = { does = "disk.Disks.list", on = on(), result = result } --: is(call, Disks_list)
				return call
			end),
			follow = own_follow and call_observer.wrap_subscription(own_follow, call_observer.create_list_wrapper(kinds.Disk(watcher)), watcher.began, function(heard)
				local call = { does = "disk.Disks.follow", on = on(), heard = heard } --: is(call, Disks_follow)
				return call
			end) or nil,
			add_image = own_add_image and function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_image(call_observer.text_wrapper.unwrap(given), own_told) end, call_observer.text_wrapper, watcher.began, function(result)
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
	if call.does == "change_plan.ChangePlan.apply_changes" then
		change_plan_observer.visit(call, change_plan_visitor(visitor))
	elseif call.does == "change_plan.ChangePlan.discard" then
		change_plan_observer.visit(call, change_plan_visitor(visitor))
	elseif call.does == "change_plan.RestorableState.plan_restore" then
		change_plan_observer.visit(call, change_plan_visitor(visitor))
	elseif call.does == "property.UnreadText.read" then
		property_observer.visit(call, property_visitor(visitor))
	elseif call.does == "file.FileContentWriter.write" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.FileContentWriter.finish" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.FileContentWriter.cancel" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.read" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.read_part" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.replace" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.replace_in_chunks" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_is_program" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_changed_at" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.delete_everywhere" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.list_properties" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_property" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.add_another_property" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.remove_property" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "folder.NewFileWriter.write" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.NewFileWriter.finish" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.NewFileWriter.cancel" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.FileEntry.remove" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.FileEntry.rename" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.FileEntry.move_to" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.FileEntry.break_hard_link" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.list" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.find_entry_by_name" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_file" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_file_in_chunks" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_hard_link" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_folder" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_link" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.subscribe_to_changes" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.remove_if_empty" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.rename" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.move_to" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.list" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.find_entry_by_name" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_file" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_file_in_chunks" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_hard_link" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_folder" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_link" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.subscribe_to_changes" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Link.remove" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.OtherEntry.remove" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.SubfolderOnlyFields.remove_if_empty" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.SubfolderOnlyFields.rename" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.SubfolderOnlyFields.move_to" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "disk.NeedsPassword.go_on" then
		walks.NeedsPassword(call.on, visitor)
		call_observer.walk_result(walks.Opened)(call.result, visitor)
	elseif call.does == "disk.Volume.find_space" then
		walks.Volume(call.on, visitor)
	elseif call.does == "disk.Volume.open" then
		walks.Volume(call.on, visitor)
		call_observer.walk_result(walks.Opened)(call.result, visitor)
	elseif call.does == "disk.Volume.close" then
		walks.Volume(call.on, visitor)
	elseif call.does == "disk.Disk.plan_division" then
		walks.Disk(call.on, visitor)
		call_observer.walk_list(walks.Wanted)(call.given, visitor)
		call_observer.walk_result(walk_change_plan_ChangePlan)(call.result, visitor)
	elseif call.does == "disk.Disk.take_out" then
		walks.Disk(call.on, visitor)
	elseif call.does == "disk.Disks.list" then
		walks.Disks(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.Disk))(call.result, visitor)
	elseif call.does == "disk.Disks.follow" then
		walks.Disks(call.on, visitor)
		call_observer.walk_subscription_event(call_observer.walk_list(walks.Disk))(call.heard, visitor)
	else
		walks.Disks(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "change_plan.ChangePlan.apply_changes" then
		return change_plan_observer.to_text(call)
	elseif call.does == "change_plan.ChangePlan.discard" then
		return change_plan_observer.to_text(call)
	elseif call.does == "change_plan.RestorableState.plan_restore" then
		return change_plan_observer.to_text(call)
	elseif call.does == "property.UnreadText.read" then
		return property_observer.to_text(call)
	elseif call.does == "file.FileContentWriter.write" then
		return file_observer.to_text(call)
	elseif call.does == "file.FileContentWriter.finish" then
		return file_observer.to_text(call)
	elseif call.does == "file.FileContentWriter.cancel" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.read" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.read_part" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.replace" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.replace_in_chunks" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.set_is_program" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.set_changed_at" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.delete_everywhere" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.list_properties" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.set_property" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.add_another_property" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.remove_property" then
		return file_observer.to_text(call)
	elseif call.does == "folder.NewFileWriter.write" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.NewFileWriter.finish" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.NewFileWriter.cancel" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.FileEntry.remove" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.FileEntry.rename" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.FileEntry.move_to" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.FileEntry.break_hard_link" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.list" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.find_entry_by_name" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.add_file" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.add_file_in_chunks" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.add_hard_link" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.add_folder" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.add_link" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.subscribe_to_changes" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.remove_if_empty" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.rename" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.move_to" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.list" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.find_entry_by_name" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.add_file" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.add_file_in_chunks" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.add_hard_link" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.add_folder" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.add_link" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.subscribe_to_changes" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Link.remove" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.OtherEntry.remove" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.SubfolderOnlyFields.remove_if_empty" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.SubfolderOnlyFields.rename" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.SubfolderOnlyFields.move_to" then
		return folder_observer.to_text(call)
	elseif call.does == "disk.NeedsPassword.go_on" then
		return texts.NeedsPassword(call.on) .. ": go_on(" .. call_observer.text_from_credentials(call.given) .. ")" .. call_observer.create_result_formatter(texts.Opened)(call.result)
	elseif call.does == "disk.Volume.find_space" then
		return texts.Volume(call.on) .. ": find_space()" .. call_observer.create_result_formatter(texts.Space)(call.result)
	elseif call.does == "disk.Volume.open" then
		return texts.Volume(call.on) .. ": open()" .. call_observer.create_result_formatter(texts.Opened)(call.result)
	elseif call.does == "disk.Volume.close" then
		return texts.Volume(call.on) .. ": close()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "disk.Disk.plan_division" then
		return texts.Disk(call.on) .. ": plan_division(" .. call_observer.create_list_formatter(texts.Wanted)(call.given) .. ")" .. call_observer.create_result_formatter(change_plan_observer.texts.ChangePlan)(call.result)
	elseif call.does == "disk.Disk.take_out" then
		return texts.Disk(call.on) .. ": take_out()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "disk.Disks.list" then
		return texts.Disks(call.on) .. ": list()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Disk))(call.result)
	elseif call.does == "disk.Disks.follow" then
		return texts.Disks(call.on) .. ": follow()" .. call_observer.create_subscription_event_formatter(call_observer.create_list_formatter(texts.Disk))(call.heard)
	else
		return texts.Disks(call.on) .. ": add_image(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.quote_text)(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
