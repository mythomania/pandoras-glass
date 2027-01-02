-- How one GPU process gives images to another one on the same graphics card, without a copy in normal memory.
local libc = require("c.libc")
local shared_gpu_images = require("draw.shared_gpu_image")

local M = {}

-- The halves of a DRM format modifier (drm_fourcc.h).
--: FormatModifier = { modifier_hi = Number, modifier_lo = Number }
-- fd: A dma-buf, which the receiver has to close. offset, pitch: In bytes. max_width_px, max_height_px: The largest image with this
--   modifier.
--: ExportedImage = { fd = libc.Descriptor, offset = Number, pitch = Number, modifier = FormatModifier, max_width_px = Number, max_height_px = Number }
-- Gets nil if exporting has failed.
--: ImageExportedCallback = Function({ Optional(ExportedImage) }, {})
-- Gets whether importing has succeeded.
--: ImageImportedCallback = Function({ Boolean }, {})
-- gpu_process_run_number: Another one after a restart, when its images are lost. device_numbers: The pairs of
-- major and minor number of the files in /dev/dri that belong to its graphics card.
--: RunningGpuProcess = { gpu_process_run_number = Number, device_numbers = List(List(Number)) }

local RunningGpuProcessFinder = {} --: is_interface(RunningGpuProcessFinder)
-- Returns nil while there is no process, or if it can't share images.
function RunningGpuProcessFinder.find_running_process()
	--: returns(Optional(RunningGpuProcess))
end

local GpuImageExporter = {} --: is_interface(GpuImageExporter); extends(GpuImageExporter, RunningGpuProcessFinder)
GpuImageExporter.find_running_process = RunningGpuProcessFinder.find_running_process
-- Returns an ID for export_image that isn't used in the current process yet.
function GpuImageExporter.allocate_exported_image_id()
	--: returns(Number)
end
-- Creates an image that commands can write, with one of these modifiers. Calls back with nil if it fails.
function GpuImageExporter.export_image(image_id, width_px, height_px, modifiers, on_exported)
	--: is(image_id, Number); is(width_px, Number); is(height_px, Number); is(modifiers, List(FormatModifier))
	--: is(on_exported, ImageExportedCallback)
	--: returns()
end
function GpuImageExporter.release_exported_image(image_id)
	--: is(image_id, Number)
	--: returns()
end

local GpuImageImporter = {} --: is_interface(GpuImageImporter); extends(GpuImageImporter, RunningGpuProcessFinder)
GpuImageImporter.find_running_process = RunningGpuProcessFinder.find_running_process
function GpuImageImporter.list_importable_format_modifiers()
	--: returns(List(FormatModifier))
end
-- Lets the process's painter paint from the image. Calls back with whether this has succeeded. Takes over the descriptor of the export.
function GpuImageImporter.import_image(shared_gpu_image, exported_image, on_imported)
	--: is(shared_gpu_image, shared_gpu_images.SharedGpuImage); is(exported_image, ExportedImage); is(on_imported, ImageImportedCallback)
	--: returns()
end
-- Only after import_image has succeeded in the current process.
function GpuImageImporter.release_imported_image(shared_gpu_image)
	--: is(shared_gpu_image, shared_gpu_images.SharedGpuImage)
	--: returns()
end

M.GpuImageExporter, M.GpuImageImporter = GpuImageExporter, GpuImageImporter

return M
