-- What of Vulkan can be called at all, and with what. Whatever isn't here can't be said by lua/gpu: write.lua makes the
-- functions from this and from what Khronos publishes (data/vulkan), so each constant here is one that no caller can get wrong.
--
-- commands, structs: { given, fixed, zero, inner }
--   given: the names of parameters or members that the caller gives or, for a struct that Vulkan fills, reads. ">0": at least 1
--   fixed: always this: a number, or the names of constants with "|" between them
--   zero: always 0, which is a value like others there
--   inner: a struct in this one that has nothing to give, and is filled with what is fixed in it
--   may: those of `given` that the caller may leave out: one struct by its address, which is NULL then, or a list, which is empty then
--   next: structs that may follow this one through pNext: the caller gives each as a field of that name, and of what Vulkan fills it
--     gets them so
--   What is in none of these is 0 or NULL, and the registry has to say that it may be left out. The length of an array, sType and
--   what a call gives back are up to write.lua.
-- extensions: which of them there may be
-- values: which of an enum's values, or of a mask's bits, there are
local M = {}

M.commands = {
	vkCreateInstance = { given = "pCreateInfo" },
	vkDestroyInstance = {}, vkDestroyDevice = {}, vkDestroyBuffer = {}, vkDestroyImage = {}, vkDestroyImageView = {}, vkFreeMemory = {},
	vkDestroyRenderPass = {}, vkDestroyFramebuffer = {}, vkDestroyShaderModule = {}, vkDestroyDescriptorSetLayout = {},
	vkDestroyPipelineLayout = {}, vkDestroyDescriptorPool = {}, vkDestroyPipeline = {}, vkDestroyCommandPool = {},
	vkFreeCommandBuffers = {}, vkDestroyFence = {}, vkDestroySemaphore = {},
	vkEnumeratePhysicalDevices = { given = "instance" },
	vkGetPhysicalDeviceProperties = { given = "physicalDevice" },
	vkGetPhysicalDeviceQueueFamilyProperties = { given = "physicalDevice" },
	vkGetPhysicalDeviceMemoryProperties = { given = "physicalDevice" },
	vkGetPhysicalDeviceFormatProperties = { given = "physicalDevice format" },
	vkGetPhysicalDeviceImageFormatProperties = { given = "physicalDevice format usage", fixed = { type = "VK_IMAGE_TYPE_2D",
		tiling = "VK_IMAGE_TILING_OPTIMAL" } },
	vkEnumerateDeviceExtensionProperties = { given = "physicalDevice" },
	-- The last two are only for cards that have the extensions of what follows their structs.
	vkGetPhysicalDeviceProperties2 = { given = "physicalDevice" },
	vkGetPhysicalDeviceFormatProperties2 = { given = "physicalDevice format" },
	vkGetPhysicalDeviceImageFormatProperties2 = { given = "physicalDevice pImageFormatInfo" },
	vkGetPhysicalDeviceExternalSemaphoreProperties = { given = "physicalDevice pExternalSemaphoreInfo" },
	vkGetImageDrmFormatModifierPropertiesEXT = { given = "device image" },
	vkGetImageSubresourceLayout = { given = "device image pSubresource" },
	vkCreateDevice = { given = "physicalDevice pCreateInfo" },
	vkGetDeviceQueue = { given = "device queueFamilyIndex", zero = "queueIndex" },
	vkCreateBuffer = { given = "device pCreateInfo" },
	vkCreateImage = { given = "device pCreateInfo" },
	vkGetBufferMemoryRequirements = { given = "device buffer" },
	vkGetImageMemoryRequirements = { given = "device image" },
	vkAllocateMemory = { given = "device pAllocateInfo" },
	-- Each buffer and image has memory of its own, from the start.
	vkBindBufferMemory = { given = "device buffer memory", zero = "memoryOffset" },
	vkBindImageMemory = { given = "device image memory", zero = "memoryOffset" },
	vkGetMemoryFdKHR = { given = "device pGetFdInfo" },
	vkMapMemory = { given = "device memory size>0", zero = "offset" },
	vkCreateImageView = { given = "device pCreateInfo" },
	vkCreateRenderPass = { given = "device pCreateInfo" },
	vkCreateFramebuffer = { given = "device pCreateInfo" },
	vkCreateShaderModule = { given = "device pCreateInfo" },
	vkCreateDescriptorSetLayout = { given = "device pCreateInfo" },
	vkCreatePipelineLayout = { given = "device pCreateInfo" },
	vkCreateDescriptorPool = { given = "device pCreateInfo" },
	vkAllocateDescriptorSets = { given = "device pAllocateInfo" },
	vkUpdateDescriptorSets = { given = "device pDescriptorWrites" },
	vkCreateGraphicsPipelines = { given = "device pCreateInfos" },
	vkCreateCommandPool = { given = "device pCreateInfo" },
	vkAllocateCommandBuffers = { given = "device pAllocateInfo" },
	vkBeginCommandBuffer = { given = "commandBuffer pBeginInfo" },
	vkEndCommandBuffer = { given = "commandBuffer" },
	vkCreateFence = { given = "device pCreateInfo" },
	vkWaitForFences = { given = "device pFences timeout", fixed = { waitAll = 1 } },
	-- Each is signaled by one order and exported after that, once.
	vkCreateSemaphore = { given = "device pCreateInfo" },
	vkGetSemaphoreFdKHR = { given = "device pGetFdInfo" },
	vkQueueSubmit = { given = "queue pSubmits fence" },
	vkCmdPipelineBarrier = { given = "commandBuffer srcStageMask dstStageMask pBufferMemoryBarriers pImageMemoryBarriers" },
	vkCmdBeginRenderPass = { given = "commandBuffer pRenderPassBegin", fixed = { contents = "VK_SUBPASS_CONTENTS_INLINE" } },
	vkCmdEndRenderPass = { given = "commandBuffer" },
	vkCmdBindPipeline = { given = "commandBuffer pipeline", fixed = { pipelineBindPoint = "VK_PIPELINE_BIND_POINT_GRAPHICS" } },
	vkCmdBindDescriptorSets = { given = "commandBuffer layout firstSet pDescriptorSets",
		fixed = { pipelineBindPoint = "VK_PIPELINE_BIND_POINT_GRAPHICS" } },
	vkCmdPushConstants = { given = "commandBuffer layout pValues", zero = "offset",
		fixed = { stageFlags = "VK_SHADER_STAGE_VERTEX_BIT|VK_SHADER_STAGE_FRAGMENT_BIT" } },
	vkCmdSetViewport = { given = "commandBuffer pViewports", zero = "firstViewport" },
	vkCmdSetScissor = { given = "commandBuffer pScissors", zero = "firstScissor" },
	vkCmdDraw = { given = "commandBuffer vertexCount>0 instanceCount>0 firstInstance", zero = "firstVertex" },
	vkCmdBindIndexBuffer = { given = "commandBuffer buffer offset indexType" },
	vkCmdDrawIndexed = { given = "commandBuffer indexCount>0 instanceCount>0 firstIndex", zero = "vertexOffset firstInstance" },
	vkCmdCopyBufferToImage = { given = "commandBuffer srcBuffer dstImage pRegions",
		fixed = { dstImageLayout = "VK_IMAGE_LAYOUT_TRANSFER_DST_OPTIMAL" } },
	vkCmdCopyImageToBuffer = { given = "commandBuffer srcImage dstBuffer pRegions",
		fixed = { srcImageLayout = "VK_IMAGE_LAYOUT_TRANSFER_SRC_OPTIMAL" } },
	vkCmdCopyImage = { given = "commandBuffer srcImage dstImage pRegions", fixed = {
		srcImageLayout = "VK_IMAGE_LAYOUT_TRANSFER_SRC_OPTIMAL", dstImageLayout = "VK_IMAGE_LAYOUT_TRANSFER_DST_OPTIMAL" } },
}

M.structs = {
	VkApplicationInfo = { fixed = { apiVersion = 0x401000 }, zero = "applicationVersion engineVersion" }, -- 1.1
	VkInstanceCreateInfo = { given = "pApplicationInfo" },
	VkPhysicalDeviceProperties = { given = "apiVersion driverVersion vendorID deviceID deviceType deviceName limits" },
	VkPhysicalDeviceLimits = { given = "maxImageDimension2D maxStorageBufferRange maxMemoryAllocationCount maxFramebufferWidth maxFramebufferHeight" },
	VkQueueFamilyProperties = { given = "queueFlags queueCount" },
	VkPhysicalDeviceMemoryProperties = { given = "memoryTypes memoryHeaps" },
	VkMemoryHeap = { given = "size" },
	VkMemoryType = { given = "propertyFlags heapIndex" },
	VkFormatProperties = { given = "optimalTilingFeatures" },
	VkImageFormatProperties = { given = "maxExtent" },
	VkMemoryRequirements = { given = "size alignment memoryTypeBits" },
	VkDeviceQueueCreateInfo = { given = "queueFamilyIndex pQueuePriorities" },
	VkPhysicalDeviceFeatures = { fixed = { robustBufferAccess = 1 } },
	VkDeviceCreateInfo = { given = "pQueueCreateInfos pEnabledFeatures ppEnabledExtensionNames" },
	VkExtensionProperties = { given = "extensionName" },
	VkPhysicalDeviceProperties2 = { next = "VkPhysicalDeviceDrmPropertiesEXT" },
	VkPhysicalDeviceDrmPropertiesEXT = { given = "hasPrimary hasRender primaryMajor primaryMinor renderMajor renderMinor" },
	VkFormatProperties2 = { next = "VkDrmFormatModifierPropertiesListEXT" },
	VkDrmFormatModifierPropertiesListEXT = { given = "pDrmFormatModifierProperties" },
	VkDrmFormatModifierPropertiesEXT = { given = "drmFormatModifier drmFormatModifierPlaneCount drmFormatModifierTilingFeatures" },
	-- Pictures that another process gets, as a dma-buf: they lie in memory as a modifier says, https://docs.kernel.org/gpu/drm-uapi.html
	VkPhysicalDeviceImageFormatInfo2 = { given = "format usage", fixed = { type = "VK_IMAGE_TYPE_2D", tiling = "VK_IMAGE_TILING_DRM_FORMAT_MODIFIER_EXT" },
		next = "VkPhysicalDeviceExternalImageFormatInfo VkPhysicalDeviceImageDrmFormatModifierInfoEXT" },
	VkPhysicalDeviceExternalImageFormatInfo = { fixed = { handleType = "VK_EXTERNAL_MEMORY_HANDLE_TYPE_DMA_BUF_BIT_EXT" } },
	VkPhysicalDeviceImageDrmFormatModifierInfoEXT = { given = "drmFormatModifier", fixed = { sharingMode = "VK_SHARING_MODE_EXCLUSIVE" } },
	VkImageFormatProperties2 = { given = "imageFormatProperties", next = "VkExternalImageFormatProperties" },
	VkExternalImageFormatProperties = { given = "externalMemoryProperties" },
	VkExternalMemoryProperties = { given = "externalMemoryFeatures" },
	VkExternalMemoryImageCreateInfo = { fixed = { handleTypes = "VK_EXTERNAL_MEMORY_HANDLE_TYPE_DMA_BUF_BIT_EXT" } },
	VkImageDrmFormatModifierListCreateInfoEXT = { given = "pDrmFormatModifiers" },
	VkImageDrmFormatModifierPropertiesEXT = { given = "drmFormatModifier" },
	VkImageSubresource = { fixed = { aspectMask = "VK_IMAGE_ASPECT_MEMORY_PLANE_0_BIT_EXT" }, zero = "mipLevel arrayLayer" },
	VkSubresourceLayout = { given = "offset rowPitch" },
	VkMemoryDedicatedAllocateInfo = { given = "image" },
	VkExportMemoryAllocateInfo = { fixed = { handleTypes = "VK_EXTERNAL_MEMORY_HANDLE_TYPE_DMA_BUF_BIT_EXT" } },
	VkMemoryGetFdInfoKHR = { given = "memory", fixed = { handleType = "VK_EXTERNAL_MEMORY_HANDLE_TYPE_DMA_BUF_BIT_EXT" } },
	VkBufferCreateInfo = { given = "size>0 usage", fixed = { sharingMode = "VK_SHARING_MODE_EXCLUSIVE" } },
	VkExtent3D = { given = "width>0 height>0", fixed = { depth = 1 } },
	VkExtent2D = { given = "width>0 height>0" },
	VkOffset2D = { given = "x y" },
	VkOffset3D = { given = "x y", zero = "z" },
	VkRect2D = { given = "offset extent" },
	VkImageCreateInfo = { given = "format extent usage tiling", fixed = { imageType = "VK_IMAGE_TYPE_2D", mipLevels = 1, arrayLayers = 1,
		samples = "VK_SAMPLE_COUNT_1_BIT", sharingMode = "VK_SHARING_MODE_EXCLUSIVE",
		initialLayout = "VK_IMAGE_LAYOUT_UNDEFINED" }, next = "VkExternalMemoryImageCreateInfo VkImageDrmFormatModifierListCreateInfoEXT" },
	VkMemoryAllocateInfo = { given = "allocationSize>0 memoryTypeIndex", next = "VkMemoryDedicatedAllocateInfo VkExportMemoryAllocateInfo" },
	VkComponentMapping = { zero = "r g b a" },
	VkImageSubresourceRange = { given = "aspectMask", fixed = { levelCount = 1, layerCount = 1 },
		zero = "baseMipLevel baseArrayLayer" },
	VkImageSubresourceLayers = { fixed = { aspectMask = "VK_IMAGE_ASPECT_COLOR_BIT", layerCount = 1 }, zero = "mipLevel baseArrayLayer" },
	VkImageViewCreateInfo = { given = "image format subresourceRange", fixed = { viewType = "VK_IMAGE_VIEW_TYPE_2D" }, inner = "components" },
	VkAttachmentDescription = { given = "format loadOp initialLayout finalLayout", fixed = { samples = "VK_SAMPLE_COUNT_1_BIT", storeOp = "VK_ATTACHMENT_STORE_OP_STORE",
		stencilLoadOp = "VK_ATTACHMENT_LOAD_OP_DONT_CARE", stencilStoreOp = "VK_ATTACHMENT_STORE_OP_DONT_CARE" } },
	VkAttachmentReference = { given = "attachment layout" },
	VkSubpassDescription = { given = "pColorAttachments pDepthStencilAttachment", may = "pDepthStencilAttachment", fixed = { pipelineBindPoint = "VK_PIPELINE_BIND_POINT_GRAPHICS" } },
	VkRenderPassCreateInfo = { given = "pAttachments pSubpasses" },
	VkFramebufferCreateInfo = { given = "renderPass pAttachments width>0 height>0", fixed = { layers = 1 } },
	VkShaderModuleCreateInfo = { given = "pCode" },
	VkDescriptorSetLayoutBinding = { given = "binding descriptorType stageFlags", fixed = { descriptorCount = 1 } },
	VkDescriptorSetLayoutCreateInfo = { given = "pBindings" },
	VkPushConstantRange = { given = "size>0", fixed = { stageFlags = "VK_SHADER_STAGE_VERTEX_BIT|VK_SHADER_STAGE_FRAGMENT_BIT" }, zero = "offset" },
	VkPipelineLayoutCreateInfo = { given = "pSetLayouts pPushConstantRanges" },
	VkDescriptorPoolSize = { given = "type descriptorCount>0" },
	VkDescriptorPoolCreateInfo = { given = "pPoolSizes", fixed = { maxSets = 1 } },
	VkDescriptorSetAllocateInfo = { given = "descriptorPool pSetLayouts" },
	VkDescriptorBufferInfo = { given = "buffer range>0", zero = "offset" },
	VkDescriptorImageInfo = { given = "imageView", fixed = { imageLayout = "VK_IMAGE_LAYOUT_SHADER_READ_ONLY_OPTIMAL" } },
	VkWriteDescriptorSet = { given = "dstSet dstBinding descriptorType pBufferInfo pImageInfo", fixed = { descriptorCount = 1 },
		zero = "dstArrayElement" },
	VkPipelineShaderStageCreateInfo = { given = "stage module", fixed = { pName = "main" } },
	VkPipelineVertexInputStateCreateInfo = {},
	VkPipelineInputAssemblyStateCreateInfo = { given = "topology", zero = "primitiveRestartEnable" },
	VkPipelineViewportStateCreateInfo = { fixed = { viewportCount = 1, scissorCount = 1 } },
	VkPipelineRasterizationStateCreateInfo = { fixed = { lineWidth = 1 }, zero = [[depthClampEnable rasterizerDiscardEnable polygonMode
		frontFace depthBiasEnable depthBiasConstantFactor depthBiasClamp depthBiasSlopeFactor]] },
	VkPipelineMultisampleStateCreateInfo = { fixed = { rasterizationSamples = "VK_SAMPLE_COUNT_1_BIT" },
		zero = "sampleShadingEnable minSampleShading alphaToCoverageEnable alphaToOneEnable" },
	VkPipelineColorBlendAttachmentState = { given = "blendEnable", fixed = { srcColorBlendFactor = "VK_BLEND_FACTOR_ONE",
		dstColorBlendFactor = "VK_BLEND_FACTOR_ONE_MINUS_SRC_ALPHA", srcAlphaBlendFactor = "VK_BLEND_FACTOR_ONE",
		dstAlphaBlendFactor = "VK_BLEND_FACTOR_ONE_MINUS_SRC_ALPHA", colorWriteMask = 15 }, zero = "colorBlendOp alphaBlendOp" },
	-- Only for pictures that have a depth: nearer covers farther.
	VkPipelineDepthStencilStateCreateInfo = { given = "depthWriteEnable depthCompareOp", fixed = { depthTestEnable = 1 },
		zero = "depthBoundsTestEnable stencilTestEnable front back minDepthBounds maxDepthBounds" },
	VkPipelineColorBlendStateCreateInfo = { given = "pAttachments", zero = "logicOpEnable logicOp blendConstants" },
	VkPipelineDynamicStateCreateInfo = { given = "pDynamicStates" },
	VkGraphicsPipelineCreateInfo = { given = [[pStages pVertexInputState pInputAssemblyState pViewportState pRasterizationState
		pMultisampleState pDepthStencilState pColorBlendState pDynamicState layout renderPass]], may = "pDepthStencilState", zero = "subpass basePipelineIndex" },
	VkCommandPoolCreateInfo = { given = "queueFamilyIndex", fixed = { flags = "VK_COMMAND_POOL_CREATE_TRANSIENT_BIT" } },
	VkCommandBufferAllocateInfo = { given = "commandPool", fixed = { level = "VK_COMMAND_BUFFER_LEVEL_PRIMARY", commandBufferCount = 1 } },
	VkCommandBufferBeginInfo = { fixed = { flags = "VK_COMMAND_BUFFER_USAGE_ONE_TIME_SUBMIT_BIT" } },
	VkFenceCreateInfo = {},
	-- A file that the kernel signals when an order is finished: https://docs.kernel.org/driver-api/sync_file.html
	VkPhysicalDeviceExternalSemaphoreInfo = { fixed = { handleType = "VK_EXTERNAL_SEMAPHORE_HANDLE_TYPE_SYNC_FD_BIT" } },
	VkExternalSemaphoreProperties = { given = "externalSemaphoreFeatures" },
	VkSemaphoreCreateInfo = { next = "VkExportSemaphoreCreateInfo" },
	VkExportSemaphoreCreateInfo = { fixed = { handleTypes = "VK_EXTERNAL_SEMAPHORE_HANDLE_TYPE_SYNC_FD_BIT" } },
	VkSemaphoreGetFdInfoKHR = { given = "semaphore", fixed = { handleType = "VK_EXTERNAL_SEMAPHORE_HANDLE_TYPE_SYNC_FD_BIT" } },
	VkSubmitInfo = { given = "pCommandBuffers pSignalSemaphores", may = "pSignalSemaphores" },
	VkBufferMemoryBarrier = { given = "srcAccessMask dstAccessMask buffer", fixed = { srcQueueFamilyIndex = "VK_QUEUE_FAMILY_IGNORED",
		dstQueueFamilyIndex = "VK_QUEUE_FAMILY_IGNORED", size = "VK_WHOLE_SIZE" }, zero = "offset" },
	VkImageMemoryBarrier = { given = "srcAccessMask dstAccessMask oldLayout newLayout srcQueueFamilyIndex dstQueueFamilyIndex image subresourceRange" },
	VkRenderPassBeginInfo = { given = "renderPass framebuffer renderArea" },
	VkViewport = { given = "width>0 height>0", fixed = { maxDepth = 1 }, zero = "x y minDepth" },
	VkBufferImageCopy = { given = "bufferOffset imageOffset imageExtent", inner = "imageSubresource", zero = "bufferRowLength bufferImageHeight" },
	VkImageCopy = { given = "srcOffset dstOffset extent", inner = "srcSubresource dstSubresource" },
}

M.extensions = [[VK_KHR_image_format_list VK_EXT_image_drm_format_modifier VK_KHR_external_memory_fd VK_EXT_external_memory_dma_buf VK_KHR_external_semaphore_fd
	VK_EXT_queue_family_foreign VK_EXT_physical_device_drm]]

M.values = {
	["API Constants"] = "VK_QUEUE_FAMILY_IGNORED VK_QUEUE_FAMILY_FOREIGN_EXT",
	VkImageTiling = "VK_IMAGE_TILING_OPTIMAL VK_IMAGE_TILING_DRM_FORMAT_MODIFIER_EXT",
	VkExternalMemoryFeatureFlagBits = "VK_EXTERNAL_MEMORY_FEATURE_EXPORTABLE_BIT",
	VkExternalSemaphoreFeatureFlagBits = "VK_EXTERNAL_SEMAPHORE_FEATURE_EXPORTABLE_BIT",
	VkFormat = "VK_FORMAT_R8_UNORM VK_FORMAT_B8G8R8A8_UNORM VK_FORMAT_D32_SFLOAT",
	VkBufferUsageFlagBits = "VK_BUFFER_USAGE_TRANSFER_SRC_BIT VK_BUFFER_USAGE_TRANSFER_DST_BIT VK_BUFFER_USAGE_STORAGE_BUFFER_BIT VK_BUFFER_USAGE_INDEX_BUFFER_BIT",
	VkIndexType = "VK_INDEX_TYPE_UINT16 VK_INDEX_TYPE_UINT32",
	VkImageUsageFlagBits = [[VK_IMAGE_USAGE_TRANSFER_SRC_BIT VK_IMAGE_USAGE_TRANSFER_DST_BIT VK_IMAGE_USAGE_SAMPLED_BIT
		VK_IMAGE_USAGE_COLOR_ATTACHMENT_BIT VK_IMAGE_USAGE_DEPTH_STENCIL_ATTACHMENT_BIT]],
	VkAttachmentLoadOp = "VK_ATTACHMENT_LOAD_OP_LOAD VK_ATTACHMENT_LOAD_OP_DONT_CARE",
	VkDescriptorType = "VK_DESCRIPTOR_TYPE_SAMPLED_IMAGE VK_DESCRIPTOR_TYPE_STORAGE_BUFFER",
	VkShaderStageFlagBits = "VK_SHADER_STAGE_VERTEX_BIT VK_SHADER_STAGE_FRAGMENT_BIT",
	VkPrimitiveTopology = "VK_PRIMITIVE_TOPOLOGY_TRIANGLE_STRIP VK_PRIMITIVE_TOPOLOGY_TRIANGLE_LIST",
	VkCompareOp = "VK_COMPARE_OP_GREATER VK_COMPARE_OP_ALWAYS",
	VkImageAspectFlagBits = "VK_IMAGE_ASPECT_COLOR_BIT VK_IMAGE_ASPECT_DEPTH_BIT",
	VkDynamicState = "VK_DYNAMIC_STATE_VIEWPORT VK_DYNAMIC_STATE_SCISSOR",
	VkPipelineStageFlagBits = [[VK_PIPELINE_STAGE_TOP_OF_PIPE_BIT VK_PIPELINE_STAGE_VERTEX_SHADER_BIT VK_PIPELINE_STAGE_FRAGMENT_SHADER_BIT
		VK_PIPELINE_STAGE_EARLY_FRAGMENT_TESTS_BIT VK_PIPELINE_STAGE_LATE_FRAGMENT_TESTS_BIT
		VK_PIPELINE_STAGE_COLOR_ATTACHMENT_OUTPUT_BIT VK_PIPELINE_STAGE_TRANSFER_BIT VK_PIPELINE_STAGE_HOST_BIT
		VK_PIPELINE_STAGE_BOTTOM_OF_PIPE_BIT]],
	VkAccessFlagBits = [[VK_ACCESS_SHADER_READ_BIT VK_ACCESS_COLOR_ATTACHMENT_READ_BIT VK_ACCESS_COLOR_ATTACHMENT_WRITE_BIT
		VK_ACCESS_TRANSFER_READ_BIT VK_ACCESS_TRANSFER_WRITE_BIT VK_ACCESS_HOST_READ_BIT VK_ACCESS_DEPTH_STENCIL_ATTACHMENT_READ_BIT
		VK_ACCESS_DEPTH_STENCIL_ATTACHMENT_WRITE_BIT]],
	VkImageLayout = [[VK_IMAGE_LAYOUT_UNDEFINED VK_IMAGE_LAYOUT_COLOR_ATTACHMENT_OPTIMAL VK_IMAGE_LAYOUT_SHADER_READ_ONLY_OPTIMAL
		VK_IMAGE_LAYOUT_TRANSFER_SRC_OPTIMAL VK_IMAGE_LAYOUT_TRANSFER_DST_OPTIMAL VK_IMAGE_LAYOUT_GENERAL
		VK_IMAGE_LAYOUT_DEPTH_STENCIL_ATTACHMENT_OPTIMAL]],
	-- What is only read.
	VkPhysicalDeviceType = "VK_PHYSICAL_DEVICE_TYPE_CPU",
	VkQueueFlagBits = "VK_QUEUE_GRAPHICS_BIT",
	VkMemoryPropertyFlagBits = [[VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT VK_MEMORY_PROPERTY_HOST_VISIBLE_BIT
		VK_MEMORY_PROPERTY_HOST_COHERENT_BIT VK_MEMORY_PROPERTY_HOST_CACHED_BIT]],
	VkFormatFeatureFlagBits = [[VK_FORMAT_FEATURE_SAMPLED_IMAGE_BIT VK_FORMAT_FEATURE_COLOR_ATTACHMENT_BIT
		VK_FORMAT_FEATURE_COLOR_ATTACHMENT_BLEND_BIT VK_FORMAT_FEATURE_TRANSFER_SRC_BIT VK_FORMAT_FEATURE_TRANSFER_DST_BIT
		VK_FORMAT_FEATURE_DEPTH_STENCIL_ATTACHMENT_BIT]],
	VkResult = [[VK_SUCCESS VK_NOT_READY VK_TIMEOUT VK_INCOMPLETE VK_ERROR_OUT_OF_HOST_MEMORY VK_ERROR_OUT_OF_DEVICE_MEMORY
		VK_ERROR_DEVICE_LOST VK_ERROR_FORMAT_NOT_SUPPORTED]],
}

return M
