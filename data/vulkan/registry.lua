-- Made by lua/gpu/from_khronos/excerpt.lua from Khronos' vk.xml of Vulkan 1.4.363.
-- Copyright 2015-2026 The Khronos Group Inc. SPDX-License-Identifier: Apache-2.0 OR MIT
return {
	commands = {
		vkAllocateCommandBuffers = {
			good = "VK_SUCCESS",
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = true, name = "pAllocateInfo", stars = 1, type = "VkCommandBufferAllocateInfo" }, { const = false, len = "pAllocateInfo->commandBufferCount", name = "pCommandBuffers", stars = 1, type = "VkCommandBuffer" } },
			result = "VkResult" },
		vkAllocateDescriptorSets = {
			good = "VK_SUCCESS",
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = true, name = "pAllocateInfo", stars = 1, type = "VkDescriptorSetAllocateInfo" }, { const = false, len = "pAllocateInfo->descriptorSetCount", name = "pDescriptorSets", stars = 1, type = "VkDescriptorSet" } },
			result = "VkResult" },
		vkAllocateMemory = {
			good = "VK_SUCCESS",
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = true, name = "pAllocateInfo", stars = 1, type = "VkMemoryAllocateInfo" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" }, { const = false, name = "pMemory", stars = 1, type = "VkDeviceMemory" } },
			result = "VkResult" },
		vkBeginCommandBuffer = {
			good = "VK_SUCCESS",
			params = { { const = false, name = "commandBuffer", stars = 0, sync = "true", type = "VkCommandBuffer" }, { const = true, name = "pBeginInfo", stars = 1, type = "VkCommandBufferBeginInfo" } },
			result = "VkResult" },
		vkBindBufferMemory = {
			good = "VK_SUCCESS",
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = false, name = "buffer", stars = 0, sync = "true", type = "VkBuffer" }, { const = false, name = "memory", stars = 0, type = "VkDeviceMemory" }, { const = false, name = "memoryOffset", stars = 0, type = "VkDeviceSize" } },
			result = "VkResult" },
		vkBindImageMemory = {
			good = "VK_SUCCESS",
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = false, name = "image", stars = 0, sync = "true", type = "VkImage" }, { const = false, name = "memory", stars = 0, type = "VkDeviceMemory" }, { const = false, name = "memoryOffset", stars = 0, type = "VkDeviceSize" } },
			result = "VkResult" },
		vkCmdBeginRenderPass = {
			params = { { const = false, name = "commandBuffer", stars = 0, sync = "true", type = "VkCommandBuffer" }, { const = true, name = "pRenderPassBegin", stars = 1, type = "VkRenderPassBeginInfo" }, { const = false, name = "contents", stars = 0, type = "VkSubpassContents" } },
			renderpass = "outside",
			result = "void" },
		vkCmdBindDescriptorSets = {
			params = { { const = false, name = "commandBuffer", stars = 0, sync = "true", type = "VkCommandBuffer" }, { const = false, name = "pipelineBindPoint", stars = 0, type = "VkPipelineBindPoint" }, { const = false, name = "layout", stars = 0, type = "VkPipelineLayout" }, { const = false, name = "firstSet", stars = 0, type = "uint32_t" }, { const = false, name = "descriptorSetCount", stars = 0, type = "uint32_t" }, { const = true, len = "descriptorSetCount", name = "pDescriptorSets", optional = "false,true", stars = 1, type = "VkDescriptorSet" }, { const = false, name = "dynamicOffsetCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, len = "dynamicOffsetCount", name = "pDynamicOffsets", stars = 1, type = "uint32_t" } },
			renderpass = "both",
			result = "void" },
		vkCmdBindIndexBuffer = {
			params = { { const = false, name = "commandBuffer", stars = 0, sync = "true", type = "VkCommandBuffer" }, { const = false, name = "buffer", optional = "true", stars = 0, type = "VkBuffer" }, { const = false, name = "offset", stars = 0, type = "VkDeviceSize" }, { const = false, name = "indexType", stars = 0, type = "VkIndexType" } },
			renderpass = "both",
			result = "void" },
		vkCmdBindPipeline = {
			params = { { const = false, name = "commandBuffer", stars = 0, sync = "true", type = "VkCommandBuffer" }, { const = false, name = "pipelineBindPoint", stars = 0, type = "VkPipelineBindPoint" }, { const = false, name = "pipeline", stars = 0, type = "VkPipeline" } },
			renderpass = "both",
			result = "void" },
		vkCmdCopyBufferToImage = {
			params = { { const = false, name = "commandBuffer", stars = 0, sync = "true", type = "VkCommandBuffer" }, { const = false, name = "srcBuffer", stars = 0, type = "VkBuffer" }, { const = false, name = "dstImage", stars = 0, type = "VkImage" }, { const = false, name = "dstImageLayout", stars = 0, type = "VkImageLayout" }, { const = false, name = "regionCount", stars = 0, type = "uint32_t" }, { const = true, len = "regionCount", name = "pRegions", stars = 1, type = "VkBufferImageCopy" } },
			renderpass = "outside",
			result = "void" },
		vkCmdCopyImage = {
			params = { { const = false, name = "commandBuffer", stars = 0, sync = "true", type = "VkCommandBuffer" }, { const = false, name = "srcImage", stars = 0, type = "VkImage" }, { const = false, name = "srcImageLayout", stars = 0, type = "VkImageLayout" }, { const = false, name = "dstImage", stars = 0, type = "VkImage" }, { const = false, name = "dstImageLayout", stars = 0, type = "VkImageLayout" }, { const = false, name = "regionCount", stars = 0, type = "uint32_t" }, { const = true, len = "regionCount", name = "pRegions", stars = 1, type = "VkImageCopy" } },
			renderpass = "outside",
			result = "void" },
		vkCmdCopyImageToBuffer = {
			params = { { const = false, name = "commandBuffer", stars = 0, sync = "true", type = "VkCommandBuffer" }, { const = false, name = "srcImage", stars = 0, type = "VkImage" }, { const = false, name = "srcImageLayout", stars = 0, type = "VkImageLayout" }, { const = false, name = "dstBuffer", stars = 0, type = "VkBuffer" }, { const = false, name = "regionCount", stars = 0, type = "uint32_t" }, { const = true, len = "regionCount", name = "pRegions", stars = 1, type = "VkBufferImageCopy" } },
			renderpass = "outside",
			result = "void" },
		vkCmdDraw = {
			params = { { const = false, name = "commandBuffer", stars = 0, sync = "true", type = "VkCommandBuffer" }, { const = false, name = "vertexCount", stars = 0, type = "uint32_t" }, { const = false, name = "instanceCount", stars = 0, type = "uint32_t" }, { const = false, name = "firstVertex", stars = 0, type = "uint32_t" }, { const = false, name = "firstInstance", stars = 0, type = "uint32_t" } },
			renderpass = "inside",
			result = "void" },
		vkCmdDrawIndexed = {
			params = { { const = false, name = "commandBuffer", stars = 0, sync = "true", type = "VkCommandBuffer" }, { const = false, name = "indexCount", stars = 0, type = "uint32_t" }, { const = false, name = "instanceCount", stars = 0, type = "uint32_t" }, { const = false, name = "firstIndex", stars = 0, type = "uint32_t" }, { const = false, name = "vertexOffset", stars = 0, type = "int32_t" }, { const = false, name = "firstInstance", stars = 0, type = "uint32_t" } },
			renderpass = "inside",
			result = "void" },
		vkCmdEndRenderPass = {
			params = { { const = false, name = "commandBuffer", stars = 0, sync = "true", type = "VkCommandBuffer" } },
			renderpass = "inside",
			result = "void" },
		vkCmdPipelineBarrier = {
			params = { { const = false, name = "commandBuffer", stars = 0, sync = "true", type = "VkCommandBuffer" }, { const = false, name = "srcStageMask", optional = "true", stars = 0, type = "VkPipelineStageFlags" }, { const = false, name = "dstStageMask", optional = "true", stars = 0, type = "VkPipelineStageFlags" }, { const = false, name = "dependencyFlags", optional = "true", stars = 0, type = "VkDependencyFlags" }, { const = false, name = "memoryBarrierCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, len = "memoryBarrierCount", name = "pMemoryBarriers", stars = 1, type = "VkMemoryBarrier" }, { const = false, name = "bufferMemoryBarrierCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, len = "bufferMemoryBarrierCount", name = "pBufferMemoryBarriers", stars = 1, type = "VkBufferMemoryBarrier" }, { const = false, name = "imageMemoryBarrierCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, len = "imageMemoryBarrierCount", name = "pImageMemoryBarriers", stars = 1, type = "VkImageMemoryBarrier" } },
			renderpass = "both",
			result = "void" },
		vkCmdPushConstants = {
			params = { { const = false, name = "commandBuffer", stars = 0, sync = "true", type = "VkCommandBuffer" }, { const = false, name = "layout", stars = 0, type = "VkPipelineLayout" }, { const = false, name = "stageFlags", stars = 0, type = "VkShaderStageFlags" }, { const = false, name = "offset", stars = 0, type = "uint32_t" }, { const = false, name = "size", stars = 0, type = "uint32_t" }, { const = true, len = "size", name = "pValues", stars = 1, type = "void" } },
			renderpass = "both",
			result = "void" },
		vkCmdSetScissor = {
			params = { { const = false, name = "commandBuffer", stars = 0, sync = "true", type = "VkCommandBuffer" }, { const = false, name = "firstScissor", stars = 0, type = "uint32_t" }, { const = false, name = "scissorCount", stars = 0, type = "uint32_t" }, { const = true, len = "scissorCount", name = "pScissors", stars = 1, type = "VkRect2D" } },
			renderpass = "both",
			result = "void" },
		vkCmdSetViewport = {
			params = { { const = false, name = "commandBuffer", stars = 0, sync = "true", type = "VkCommandBuffer" }, { const = false, name = "firstViewport", stars = 0, type = "uint32_t" }, { const = false, name = "viewportCount", stars = 0, type = "uint32_t" }, { const = true, len = "viewportCount", name = "pViewports", stars = 1, type = "VkViewport" } },
			renderpass = "both",
			result = "void" },
		vkCreateBuffer = {
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = true, name = "pCreateInfo", stars = 1, type = "VkBufferCreateInfo" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" }, { const = false, name = "pBuffer", stars = 1, type = "VkBuffer" } },
			result = "VkResult" },
		vkCreateCommandPool = {
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = true, name = "pCreateInfo", stars = 1, type = "VkCommandPoolCreateInfo" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" }, { const = false, name = "pCommandPool", stars = 1, type = "VkCommandPool" } },
			result = "VkResult" },
		vkCreateDescriptorPool = {
			good = "VK_SUCCESS",
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = true, name = "pCreateInfo", stars = 1, type = "VkDescriptorPoolCreateInfo" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" }, { const = false, name = "pDescriptorPool", stars = 1, type = "VkDescriptorPool" } },
			result = "VkResult" },
		vkCreateDescriptorSetLayout = {
			good = "VK_SUCCESS",
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = true, name = "pCreateInfo", stars = 1, type = "VkDescriptorSetLayoutCreateInfo" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" }, { const = false, name = "pSetLayout", stars = 1, type = "VkDescriptorSetLayout" } },
			result = "VkResult" },
		vkCreateDevice = {
			good = "VK_SUCCESS",
			params = { { const = false, name = "physicalDevice", stars = 0, type = "VkPhysicalDevice" }, { const = true, name = "pCreateInfo", stars = 1, type = "VkDeviceCreateInfo" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" }, { const = false, name = "pDevice", stars = 1, type = "VkDevice" } },
			result = "VkResult" },
		vkCreateFence = {
			good = "VK_SUCCESS",
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = true, name = "pCreateInfo", stars = 1, type = "VkFenceCreateInfo" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" }, { const = false, name = "pFence", stars = 1, type = "VkFence" } },
			result = "VkResult" },
		vkCreateFramebuffer = {
			good = "VK_SUCCESS",
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = true, name = "pCreateInfo", stars = 1, type = "VkFramebufferCreateInfo" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" }, { const = false, name = "pFramebuffer", stars = 1, type = "VkFramebuffer" } },
			result = "VkResult" },
		vkCreateGraphicsPipelines = {
			good = "VK_SUCCESS,VK_PIPELINE_COMPILE_REQUIRED_EXT",
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = false, name = "pipelineCache", optional = "true", stars = 0, sync = "maybe", type = "VkPipelineCache" }, { const = false, name = "createInfoCount", stars = 0, type = "uint32_t" }, { const = true, len = "createInfoCount", name = "pCreateInfos", stars = 1, type = "VkGraphicsPipelineCreateInfo" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" }, { const = false, len = "createInfoCount", name = "pPipelines", stars = 1, type = "VkPipeline" } },
			result = "VkResult" },
		vkCreateImage = {
			good = "VK_SUCCESS",
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = true, name = "pCreateInfo", stars = 1, type = "VkImageCreateInfo" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" }, { const = false, name = "pImage", stars = 1, type = "VkImage" } },
			result = "VkResult" },
		vkCreateImageView = {
			good = "VK_SUCCESS",
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = true, name = "pCreateInfo", stars = 1, type = "VkImageViewCreateInfo" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" }, { const = false, name = "pView", stars = 1, type = "VkImageView" } },
			result = "VkResult" },
		vkCreateInstance = {
			params = { { const = true, name = "pCreateInfo", stars = 1, type = "VkInstanceCreateInfo" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" }, { const = false, name = "pInstance", stars = 1, type = "VkInstance" } },
			result = "VkResult" },
		vkCreatePipelineLayout = {
			good = "VK_SUCCESS",
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = true, name = "pCreateInfo", stars = 1, type = "VkPipelineLayoutCreateInfo" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" }, { const = false, name = "pPipelineLayout", stars = 1, type = "VkPipelineLayout" } },
			result = "VkResult" },
		vkCreateRenderPass = {
			good = "VK_SUCCESS",
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = true, name = "pCreateInfo", stars = 1, type = "VkRenderPassCreateInfo" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" }, { const = false, name = "pRenderPass", stars = 1, type = "VkRenderPass" } },
			result = "VkResult" },
		vkCreateSemaphore = {
			good = "VK_SUCCESS",
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = true, name = "pCreateInfo", stars = 1, type = "VkSemaphoreCreateInfo" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" }, { const = false, name = "pSemaphore", stars = 1, type = "VkSemaphore" } },
			result = "VkResult" },
		vkCreateShaderModule = {
			good = "VK_SUCCESS",
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = true, name = "pCreateInfo", stars = 1, type = "VkShaderModuleCreateInfo" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" }, { const = false, name = "pShaderModule", stars = 1, type = "VkShaderModule" } },
			result = "VkResult" },
		vkDestroyBuffer = {
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = false, name = "buffer", optional = "true", stars = 0, sync = "true", type = "VkBuffer" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" } },
			result = "void" },
		vkDestroyCommandPool = {
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = false, name = "commandPool", optional = "true", stars = 0, sync = "true", type = "VkCommandPool" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" } },
			result = "void" },
		vkDestroyDescriptorPool = {
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = false, name = "descriptorPool", optional = "true", stars = 0, sync = "true", type = "VkDescriptorPool" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" } },
			result = "void" },
		vkDestroyDescriptorSetLayout = {
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = false, name = "descriptorSetLayout", optional = "true", stars = 0, sync = "true", type = "VkDescriptorSetLayout" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" } },
			result = "void" },
		vkDestroyDevice = {
			params = { { const = false, name = "device", optional = "true", stars = 0, sync = "true", type = "VkDevice" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" } },
			result = "void" },
		vkDestroyFence = {
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = false, name = "fence", optional = "true", stars = 0, sync = "true", type = "VkFence" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" } },
			result = "void" },
		vkDestroyFramebuffer = {
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = false, name = "framebuffer", optional = "true", stars = 0, sync = "true", type = "VkFramebuffer" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" } },
			result = "void" },
		vkDestroyImage = {
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = false, name = "image", optional = "true", stars = 0, sync = "true", type = "VkImage" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" } },
			result = "void" },
		vkDestroyImageView = {
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = false, name = "imageView", optional = "true", stars = 0, sync = "true", type = "VkImageView" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" } },
			result = "void" },
		vkDestroyInstance = {
			params = { { const = false, name = "instance", optional = "true", stars = 0, sync = "true", type = "VkInstance" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" } },
			result = "void" },
		vkDestroyPipeline = {
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = false, name = "pipeline", optional = "true", stars = 0, sync = "true", type = "VkPipeline" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" } },
			result = "void" },
		vkDestroyPipelineLayout = {
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = false, name = "pipelineLayout", optional = "true", stars = 0, sync = "true", type = "VkPipelineLayout" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" } },
			result = "void" },
		vkDestroyRenderPass = {
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = false, name = "renderPass", optional = "true", stars = 0, sync = "true", type = "VkRenderPass" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" } },
			result = "void" },
		vkDestroySemaphore = {
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = false, name = "semaphore", optional = "true", stars = 0, sync = "true", type = "VkSemaphore" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" } },
			result = "void" },
		vkDestroyShaderModule = {
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = false, name = "shaderModule", optional = "true", stars = 0, sync = "true", type = "VkShaderModule" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" } },
			result = "void" },
		vkEndCommandBuffer = {
			good = "VK_SUCCESS",
			params = { { const = false, name = "commandBuffer", stars = 0, sync = "true", type = "VkCommandBuffer" } },
			result = "VkResult" },
		vkEnumerateDeviceExtensionProperties = {
			good = "VK_SUCCESS,VK_INCOMPLETE",
			params = { { const = false, name = "physicalDevice", stars = 0, type = "VkPhysicalDevice" }, { const = true, len = "null-terminated", name = "pLayerName", optional = "true", stars = 1, type = "char" }, { const = false, name = "pPropertyCount", optional = "false,true", stars = 1, type = "uint32_t" }, { const = false, len = "pPropertyCount", name = "pProperties", optional = "true", stars = 1, type = "VkExtensionProperties" } },
			result = "VkResult" },
		vkEnumeratePhysicalDevices = {
			good = "VK_SUCCESS,VK_INCOMPLETE",
			params = { { const = false, name = "instance", stars = 0, type = "VkInstance" }, { const = false, name = "pPhysicalDeviceCount", optional = "false,true", stars = 1, type = "uint32_t" }, { const = false, len = "pPhysicalDeviceCount", name = "pPhysicalDevices", optional = "true", stars = 1, type = "VkPhysicalDevice" } },
			result = "VkResult" },
		vkFreeCommandBuffers = {
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = false, name = "commandPool", stars = 0, sync = "true", type = "VkCommandPool" }, { const = false, name = "commandBufferCount", stars = 0, type = "uint32_t" }, { const = true, free = true, len = "commandBufferCount", name = "pCommandBuffers", stars = 1, sync = "true", type = "VkCommandBuffer" } },
			result = "void" },
		vkFreeMemory = {
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = false, name = "memory", optional = "true", stars = 0, sync = "true", type = "VkDeviceMemory" }, { const = true, name = "pAllocator", optional = "true", stars = 1, type = "VkAllocationCallbacks" } },
			result = "void" },
		vkGetBufferMemoryRequirements = {
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = false, name = "buffer", stars = 0, type = "VkBuffer" }, { const = false, name = "pMemoryRequirements", stars = 1, type = "VkMemoryRequirements" } },
			result = "void" },
		vkGetDeviceQueue = {
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = false, name = "queueFamilyIndex", stars = 0, type = "uint32_t" }, { const = false, name = "queueIndex", stars = 0, type = "uint32_t" }, { const = false, name = "pQueue", stars = 1, type = "VkQueue" } },
			result = "void" },
		vkGetImageDrmFormatModifierPropertiesEXT = {
			good = "VK_SUCCESS",
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = false, name = "image", stars = 0, type = "VkImage" }, { const = false, name = "pProperties", stars = 1, type = "VkImageDrmFormatModifierPropertiesEXT" } },
			result = "VkResult" },
		vkGetImageMemoryRequirements = {
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = false, name = "image", stars = 0, type = "VkImage" }, { const = false, name = "pMemoryRequirements", stars = 1, type = "VkMemoryRequirements" } },
			result = "void" },
		vkGetImageSubresourceLayout = {
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = false, name = "image", stars = 0, type = "VkImage" }, { const = true, name = "pSubresource", stars = 1, type = "VkImageSubresource" }, { const = false, name = "pLayout", stars = 1, type = "VkSubresourceLayout" } },
			result = "void" },
		vkGetMemoryFdKHR = {
			good = "VK_SUCCESS",
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = true, name = "pGetFdInfo", stars = 1, type = "VkMemoryGetFdInfoKHR" }, { const = false, name = "pFd", stars = 1, type = "int" } },
			result = "VkResult" },
		vkGetPhysicalDeviceExternalSemaphoreProperties = {
			params = { { const = false, name = "physicalDevice", stars = 0, type = "VkPhysicalDevice" }, { const = true, name = "pExternalSemaphoreInfo", stars = 1, type = "VkPhysicalDeviceExternalSemaphoreInfo" }, { const = false, name = "pExternalSemaphoreProperties", stars = 1, type = "VkExternalSemaphoreProperties" } },
			result = "void" },
		vkGetPhysicalDeviceFormatProperties = {
			params = { { const = false, name = "physicalDevice", stars = 0, type = "VkPhysicalDevice" }, { const = false, name = "format", stars = 0, type = "VkFormat" }, { const = false, name = "pFormatProperties", stars = 1, type = "VkFormatProperties" } },
			result = "void" },
		vkGetPhysicalDeviceFormatProperties2 = {
			params = { { const = false, name = "physicalDevice", stars = 0, type = "VkPhysicalDevice" }, { const = false, name = "format", stars = 0, type = "VkFormat" }, { const = false, name = "pFormatProperties", stars = 1, type = "VkFormatProperties2" } },
			result = "void" },
		vkGetPhysicalDeviceImageFormatProperties = {
			good = "VK_SUCCESS",
			params = { { const = false, name = "physicalDevice", stars = 0, type = "VkPhysicalDevice" }, { const = false, name = "format", stars = 0, type = "VkFormat" }, { const = false, name = "type", stars = 0, type = "VkImageType" }, { const = false, name = "tiling", stars = 0, type = "VkImageTiling" }, { const = false, name = "usage", stars = 0, type = "VkImageUsageFlags" }, { const = false, name = "flags", optional = "true", stars = 0, type = "VkImageCreateFlags" }, { const = false, name = "pImageFormatProperties", stars = 1, type = "VkImageFormatProperties" } },
			result = "VkResult" },
		vkGetPhysicalDeviceImageFormatProperties2 = {
			params = { { const = false, name = "physicalDevice", stars = 0, type = "VkPhysicalDevice" }, { const = true, name = "pImageFormatInfo", stars = 1, type = "VkPhysicalDeviceImageFormatInfo2" }, { const = false, name = "pImageFormatProperties", stars = 1, type = "VkImageFormatProperties2" } },
			result = "VkResult" },
		vkGetPhysicalDeviceMemoryProperties = {
			params = { { const = false, name = "physicalDevice", stars = 0, type = "VkPhysicalDevice" }, { const = false, name = "pMemoryProperties", stars = 1, type = "VkPhysicalDeviceMemoryProperties" } },
			result = "void" },
		vkGetPhysicalDeviceProperties = {
			params = { { const = false, name = "physicalDevice", stars = 0, type = "VkPhysicalDevice" }, { const = false, name = "pProperties", stars = 1, type = "VkPhysicalDeviceProperties" } },
			result = "void" },
		vkGetPhysicalDeviceProperties2 = {
			params = { { const = false, name = "physicalDevice", stars = 0, type = "VkPhysicalDevice" }, { const = false, name = "pProperties", stars = 1, type = "VkPhysicalDeviceProperties2" } },
			result = "void" },
		vkGetPhysicalDeviceQueueFamilyProperties = {
			params = { { const = false, name = "physicalDevice", stars = 0, type = "VkPhysicalDevice" }, { const = false, name = "pQueueFamilyPropertyCount", optional = "false,true", stars = 1, type = "uint32_t" }, { const = false, len = "pQueueFamilyPropertyCount", name = "pQueueFamilyProperties", optional = "true", stars = 1, type = "VkQueueFamilyProperties" } },
			result = "void" },
		vkGetSemaphoreFdKHR = {
			good = "VK_SUCCESS",
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = true, name = "pGetFdInfo", stars = 1, type = "VkSemaphoreGetFdInfoKHR" }, { const = false, name = "pFd", stars = 1, type = "int" } },
			result = "VkResult" },
		vkMapMemory = {
			good = "VK_SUCCESS",
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = false, name = "memory", stars = 0, sync = "true", type = "VkDeviceMemory" }, { const = false, name = "offset", stars = 0, type = "VkDeviceSize" }, { const = false, name = "size", stars = 0, type = "VkDeviceSize" }, { const = false, name = "flags", optional = "true", stars = 0, type = "VkMemoryMapFlags" }, { const = false, name = "ppData", optional = "false,true", stars = 2, type = "void" } },
			result = "VkResult" },
		vkQueueSubmit = {
			good = "VK_SUCCESS",
			params = { { const = false, name = "queue", stars = 0, sync = "maybe", type = "VkQueue" }, { const = false, name = "submitCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, len = "submitCount", name = "pSubmits", stars = 1, type = "VkSubmitInfo" }, { const = false, name = "fence", optional = "true", stars = 0, sync = "true", type = "VkFence" } },
			result = "VkResult" },
		vkUpdateDescriptorSets = {
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = false, name = "descriptorWriteCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, len = "descriptorWriteCount", name = "pDescriptorWrites", stars = 1, sync = "maybe:pDescriptorWrites[].dstSet", type = "VkWriteDescriptorSet" }, { const = false, name = "descriptorCopyCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, len = "descriptorCopyCount", name = "pDescriptorCopies", stars = 1, type = "VkCopyDescriptorSet" } },
			result = "void" },
		vkWaitForFences = {
			good = "VK_SUCCESS,VK_TIMEOUT",
			params = { { const = false, name = "device", stars = 0, type = "VkDevice" }, { const = false, name = "fenceCount", stars = 0, type = "uint32_t" }, { const = true, len = "fenceCount", name = "pFences", stars = 1, type = "VkFence" }, { const = false, name = "waitAll", stars = 0, type = "VkBool32" }, { const = false, name = "timeout", stars = 0, type = "uint64_t" } },
			result = "VkResult" } },
	constants = {
		VK_ACCESS_COLOR_ATTACHMENT_READ_BIT = {
			128,
			"VkAccessFlagBits" },
		VK_ACCESS_COLOR_ATTACHMENT_WRITE_BIT = {
			256,
			"VkAccessFlagBits" },
		VK_ACCESS_DEPTH_STENCIL_ATTACHMENT_READ_BIT = {
			512,
			"VkAccessFlagBits" },
		VK_ACCESS_DEPTH_STENCIL_ATTACHMENT_WRITE_BIT = {
			1024,
			"VkAccessFlagBits" },
		VK_ACCESS_HOST_READ_BIT = {
			8192,
			"VkAccessFlagBits" },
		VK_ACCESS_SHADER_READ_BIT = {
			32,
			"VkAccessFlagBits" },
		VK_ACCESS_TRANSFER_READ_BIT = {
			2048,
			"VkAccessFlagBits" },
		VK_ACCESS_TRANSFER_WRITE_BIT = {
			4096,
			"VkAccessFlagBits" },
		VK_ATTACHMENT_LOAD_OP_DONT_CARE = {
			2,
			"VkAttachmentLoadOp" },
		VK_ATTACHMENT_LOAD_OP_LOAD = {
			0,
			"VkAttachmentLoadOp" },
		VK_ATTACHMENT_STORE_OP_DONT_CARE = {
			1,
			"VkAttachmentStoreOp" },
		VK_ATTACHMENT_STORE_OP_STORE = {
			0,
			"VkAttachmentStoreOp" },
		VK_BLEND_FACTOR_ONE = {
			1,
			"VkBlendFactor" },
		VK_BLEND_FACTOR_ONE_MINUS_SRC_ALPHA = {
			7,
			"VkBlendFactor" },
		VK_BUFFER_USAGE_INDEX_BUFFER_BIT = {
			64,
			"VkBufferUsageFlagBits" },
		VK_BUFFER_USAGE_STORAGE_BUFFER_BIT = {
			32,
			"VkBufferUsageFlagBits" },
		VK_BUFFER_USAGE_TRANSFER_DST_BIT = {
			2,
			"VkBufferUsageFlagBits" },
		VK_BUFFER_USAGE_TRANSFER_SRC_BIT = {
			1,
			"VkBufferUsageFlagBits" },
		VK_COMMAND_BUFFER_LEVEL_PRIMARY = {
			0,
			"VkCommandBufferLevel" },
		VK_COMMAND_BUFFER_USAGE_ONE_TIME_SUBMIT_BIT = {
			1,
			"VkCommandBufferUsageFlagBits" },
		VK_COMMAND_POOL_CREATE_TRANSIENT_BIT = {
			1,
			"VkCommandPoolCreateFlagBits" },
		VK_COMPARE_OP_ALWAYS = {
			7,
			"VkCompareOp" },
		VK_COMPARE_OP_GREATER = {
			4,
			"VkCompareOp" },
		VK_DESCRIPTOR_TYPE_SAMPLED_IMAGE = {
			2,
			"VkDescriptorType" },
		VK_DESCRIPTOR_TYPE_STORAGE_BUFFER = {
			7,
			"VkDescriptorType" },
		VK_DYNAMIC_STATE_SCISSOR = {
			1,
			"VkDynamicState" },
		VK_DYNAMIC_STATE_VIEWPORT = {
			0,
			"VkDynamicState" },
		VK_ERROR_DEVICE_LOST = {
			-4,
			"VkResult" },
		VK_ERROR_FORMAT_NOT_SUPPORTED = {
			-11,
			"VkResult" },
		VK_ERROR_OUT_OF_DEVICE_MEMORY = {
			-2,
			"VkResult" },
		VK_ERROR_OUT_OF_HOST_MEMORY = {
			-1,
			"VkResult" },
		VK_EXTERNAL_MEMORY_FEATURE_EXPORTABLE_BIT = {
			2,
			"VkExternalMemoryFeatureFlagBits" },
		VK_EXTERNAL_MEMORY_HANDLE_TYPE_DMA_BUF_BIT_EXT = {
			512,
			"VkExternalMemoryHandleTypeFlagBits" },
		VK_EXTERNAL_SEMAPHORE_FEATURE_EXPORTABLE_BIT = {
			1,
			"VkExternalSemaphoreFeatureFlagBits" },
		VK_EXTERNAL_SEMAPHORE_HANDLE_TYPE_SYNC_FD_BIT = {
			16,
			"VkExternalSemaphoreHandleTypeFlagBits" },
		VK_FORMAT_B8G8R8A8_UNORM = {
			44,
			"VkFormat" },
		VK_FORMAT_D32_SFLOAT = {
			126,
			"VkFormat" },
		VK_FORMAT_FEATURE_COLOR_ATTACHMENT_BIT = {
			128,
			"VkFormatFeatureFlagBits" },
		VK_FORMAT_FEATURE_COLOR_ATTACHMENT_BLEND_BIT = {
			256,
			"VkFormatFeatureFlagBits" },
		VK_FORMAT_FEATURE_DEPTH_STENCIL_ATTACHMENT_BIT = {
			512,
			"VkFormatFeatureFlagBits" },
		VK_FORMAT_FEATURE_SAMPLED_IMAGE_BIT = {
			1,
			"VkFormatFeatureFlagBits" },
		VK_FORMAT_FEATURE_TRANSFER_DST_BIT = {
			32768,
			"VkFormatFeatureFlagBits" },
		VK_FORMAT_FEATURE_TRANSFER_SRC_BIT = {
			16384,
			"VkFormatFeatureFlagBits" },
		VK_FORMAT_R8_UNORM = {
			9,
			"VkFormat" },
		VK_IMAGE_ASPECT_COLOR_BIT = {
			1,
			"VkImageAspectFlagBits" },
		VK_IMAGE_ASPECT_DEPTH_BIT = {
			2,
			"VkImageAspectFlagBits" },
		VK_IMAGE_ASPECT_MEMORY_PLANE_0_BIT_EXT = {
			128,
			"VkImageAspectFlagBits" },
		VK_IMAGE_LAYOUT_COLOR_ATTACHMENT_OPTIMAL = {
			2,
			"VkImageLayout" },
		VK_IMAGE_LAYOUT_DEPTH_STENCIL_ATTACHMENT_OPTIMAL = {
			3,
			"VkImageLayout" },
		VK_IMAGE_LAYOUT_GENERAL = {
			1,
			"VkImageLayout" },
		VK_IMAGE_LAYOUT_SHADER_READ_ONLY_OPTIMAL = {
			5,
			"VkImageLayout" },
		VK_IMAGE_LAYOUT_TRANSFER_DST_OPTIMAL = {
			7,
			"VkImageLayout" },
		VK_IMAGE_LAYOUT_TRANSFER_SRC_OPTIMAL = {
			6,
			"VkImageLayout" },
		VK_IMAGE_LAYOUT_UNDEFINED = {
			0,
			"VkImageLayout" },
		VK_IMAGE_TILING_DRM_FORMAT_MODIFIER_EXT = {
			1000158000,
			"VkImageTiling" },
		VK_IMAGE_TILING_OPTIMAL = {
			0,
			"VkImageTiling" },
		VK_IMAGE_TYPE_2D = {
			1,
			"VkImageType" },
		VK_IMAGE_USAGE_COLOR_ATTACHMENT_BIT = {
			16,
			"VkImageUsageFlagBits" },
		VK_IMAGE_USAGE_DEPTH_STENCIL_ATTACHMENT_BIT = {
			32,
			"VkImageUsageFlagBits" },
		VK_IMAGE_USAGE_SAMPLED_BIT = {
			4,
			"VkImageUsageFlagBits" },
		VK_IMAGE_USAGE_TRANSFER_DST_BIT = {
			2,
			"VkImageUsageFlagBits" },
		VK_IMAGE_USAGE_TRANSFER_SRC_BIT = {
			1,
			"VkImageUsageFlagBits" },
		VK_IMAGE_VIEW_TYPE_2D = {
			1,
			"VkImageViewType" },
		VK_INCOMPLETE = {
			5,
			"VkResult" },
		VK_INDEX_TYPE_UINT16 = {
			0,
			"VkIndexType" },
		VK_INDEX_TYPE_UINT32 = {
			1,
			"VkIndexType" },
		VK_MAX_EXTENSION_NAME_SIZE = {
			256,
			"API Constants" },
		VK_MAX_MEMORY_HEAPS = {
			16,
			"API Constants" },
		VK_MAX_MEMORY_TYPES = {
			32,
			"API Constants" },
		VK_MAX_PHYSICAL_DEVICE_NAME_SIZE = {
			256,
			"API Constants" },
		VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT = {
			1,
			"VkMemoryPropertyFlagBits" },
		VK_MEMORY_PROPERTY_HOST_CACHED_BIT = {
			8,
			"VkMemoryPropertyFlagBits" },
		VK_MEMORY_PROPERTY_HOST_COHERENT_BIT = {
			4,
			"VkMemoryPropertyFlagBits" },
		VK_MEMORY_PROPERTY_HOST_VISIBLE_BIT = {
			2,
			"VkMemoryPropertyFlagBits" },
		VK_NOT_READY = {
			1,
			"VkResult" },
		VK_PHYSICAL_DEVICE_TYPE_CPU = {
			4,
			"VkPhysicalDeviceType" },
		VK_PIPELINE_BIND_POINT_GRAPHICS = {
			0,
			"VkPipelineBindPoint" },
		VK_PIPELINE_STAGE_BOTTOM_OF_PIPE_BIT = {
			8192,
			"VkPipelineStageFlagBits" },
		VK_PIPELINE_STAGE_COLOR_ATTACHMENT_OUTPUT_BIT = {
			1024,
			"VkPipelineStageFlagBits" },
		VK_PIPELINE_STAGE_EARLY_FRAGMENT_TESTS_BIT = {
			256,
			"VkPipelineStageFlagBits" },
		VK_PIPELINE_STAGE_FRAGMENT_SHADER_BIT = {
			128,
			"VkPipelineStageFlagBits" },
		VK_PIPELINE_STAGE_HOST_BIT = {
			16384,
			"VkPipelineStageFlagBits" },
		VK_PIPELINE_STAGE_LATE_FRAGMENT_TESTS_BIT = {
			512,
			"VkPipelineStageFlagBits" },
		VK_PIPELINE_STAGE_TOP_OF_PIPE_BIT = {
			1,
			"VkPipelineStageFlagBits" },
		VK_PIPELINE_STAGE_TRANSFER_BIT = {
			4096,
			"VkPipelineStageFlagBits" },
		VK_PIPELINE_STAGE_VERTEX_SHADER_BIT = {
			8,
			"VkPipelineStageFlagBits" },
		VK_PRIMITIVE_TOPOLOGY_TRIANGLE_LIST = {
			3,
			"VkPrimitiveTopology" },
		VK_PRIMITIVE_TOPOLOGY_TRIANGLE_STRIP = {
			4,
			"VkPrimitiveTopology" },
		VK_QUEUE_FAMILY_FOREIGN_EXT = {
			4294967293,
			"API Constants" },
		VK_QUEUE_FAMILY_IGNORED = {
			4294967295,
			"API Constants" },
		VK_QUEUE_GRAPHICS_BIT = {
			1,
			"VkQueueFlagBits" },
		VK_SAMPLE_COUNT_1_BIT = {
			1,
			"VkSampleCountFlagBits" },
		VK_SHADER_STAGE_FRAGMENT_BIT = {
			16,
			"VkShaderStageFlagBits" },
		VK_SHADER_STAGE_VERTEX_BIT = {
			1,
			"VkShaderStageFlagBits" },
		VK_SHARING_MODE_EXCLUSIVE = {
			0,
			"VkSharingMode" },
		VK_STRUCTURE_TYPE_APPLICATION_INFO = {
			0,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_BUFFER_CREATE_INFO = {
			12,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_BUFFER_MEMORY_BARRIER = {
			44,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_COMMAND_BUFFER_ALLOCATE_INFO = {
			40,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_COMMAND_BUFFER_BEGIN_INFO = {
			42,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_COMMAND_POOL_CREATE_INFO = {
			39,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_DESCRIPTOR_POOL_CREATE_INFO = {
			33,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_DESCRIPTOR_SET_ALLOCATE_INFO = {
			34,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_DESCRIPTOR_SET_LAYOUT_CREATE_INFO = {
			32,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_DEVICE_CREATE_INFO = {
			3,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_DEVICE_QUEUE_CREATE_INFO = {
			2,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_DRM_FORMAT_MODIFIER_PROPERTIES_LIST_EXT = {
			1000158000,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_EXPORT_MEMORY_ALLOCATE_INFO = {
			1000072002,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_EXPORT_SEMAPHORE_CREATE_INFO = {
			1000077000,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_EXTERNAL_IMAGE_FORMAT_PROPERTIES = {
			1000071001,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_EXTERNAL_MEMORY_IMAGE_CREATE_INFO = {
			1000072001,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_EXTERNAL_SEMAPHORE_PROPERTIES = {
			1000076001,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_FENCE_CREATE_INFO = {
			8,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_FORMAT_PROPERTIES_2 = {
			1000059002,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_FRAMEBUFFER_CREATE_INFO = {
			37,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_GRAPHICS_PIPELINE_CREATE_INFO = {
			28,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_IMAGE_CREATE_INFO = {
			14,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_IMAGE_DRM_FORMAT_MODIFIER_LIST_CREATE_INFO_EXT = {
			1000158003,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_IMAGE_DRM_FORMAT_MODIFIER_PROPERTIES_EXT = {
			1000158005,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_IMAGE_FORMAT_PROPERTIES_2 = {
			1000059003,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_IMAGE_MEMORY_BARRIER = {
			45,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_IMAGE_VIEW_CREATE_INFO = {
			15,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO = {
			1,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_INFO = {
			5,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_MEMORY_DEDICATED_ALLOCATE_INFO = {
			1000127001,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_MEMORY_GET_FD_INFO_KHR = {
			1000074002,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_DRM_PROPERTIES_EXT = {
			1000353000,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_EXTERNAL_IMAGE_FORMAT_INFO = {
			1000071000,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_EXTERNAL_SEMAPHORE_INFO = {
			1000076000,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_IMAGE_DRM_FORMAT_MODIFIER_INFO_EXT = {
			1000158002,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_IMAGE_FORMAT_INFO_2 = {
			1000059004,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_PROPERTIES_2 = {
			1000059001,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_PIPELINE_COLOR_BLEND_STATE_CREATE_INFO = {
			26,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_PIPELINE_DEPTH_STENCIL_STATE_CREATE_INFO = {
			25,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_PIPELINE_DYNAMIC_STATE_CREATE_INFO = {
			27,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_PIPELINE_INPUT_ASSEMBLY_STATE_CREATE_INFO = {
			20,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_PIPELINE_LAYOUT_CREATE_INFO = {
			30,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_PIPELINE_MULTISAMPLE_STATE_CREATE_INFO = {
			24,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_PIPELINE_RASTERIZATION_STATE_CREATE_INFO = {
			23,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO = {
			18,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_PIPELINE_VERTEX_INPUT_STATE_CREATE_INFO = {
			19,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_PIPELINE_VIEWPORT_STATE_CREATE_INFO = {
			22,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_RENDER_PASS_BEGIN_INFO = {
			43,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_RENDER_PASS_CREATE_INFO = {
			38,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_SEMAPHORE_CREATE_INFO = {
			9,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_SEMAPHORE_GET_FD_INFO_KHR = {
			1000079001,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_SHADER_MODULE_CREATE_INFO = {
			16,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_SUBMIT_INFO = {
			4,
			"VkStructureType" },
		VK_STRUCTURE_TYPE_WRITE_DESCRIPTOR_SET = {
			35,
			"VkStructureType" },
		VK_SUBPASS_CONTENTS_INLINE = {
			0,
			"VkSubpassContents" },
		VK_SUCCESS = {
			0,
			"VkResult" },
		VK_TIMEOUT = {
			2,
			"VkResult" },
		VK_UUID_SIZE = {
			16,
			"API Constants" },
		VK_WHOLE_SIZE = {
			"whole",
			"API Constants" } },
	enums = {
		VkAccessFlags = {
			bits = "VkAccessFlagBits" },
		VkAttachmentDescriptionFlags = {
			bits = "VkAttachmentDescriptionFlagBits" },
		VkAttachmentLoadOp = {
			 },
		VkAttachmentStoreOp = {
			 },
		VkBlendFactor = {
			 },
		VkBlendOp = {
			 },
		VkBufferCreateFlags = {
			bits = "VkBufferCreateFlagBits" },
		VkBufferUsageFlags = {
			bits = "VkBufferUsageFlagBits" },
		VkColorComponentFlags = {
			bits = "VkColorComponentFlagBits" },
		VkCommandBufferLevel = {
			 },
		VkCommandBufferUsageFlags = {
			bits = "VkCommandBufferUsageFlagBits" },
		VkCommandPoolCreateFlags = {
			bits = "VkCommandPoolCreateFlagBits" },
		VkCompareOp = {
			 },
		VkComponentSwizzle = {
			 },
		VkCullModeFlags = {
			bits = "VkCullModeFlagBits" },
		VkDependencyFlags = {
			bits = "VkDependencyFlagBits" },
		VkDescriptorPoolCreateFlags = {
			bits = "VkDescriptorPoolCreateFlagBits" },
		VkDescriptorSetLayoutCreateFlags = {
			bits = "VkDescriptorSetLayoutCreateFlagBits" },
		VkDescriptorType = {
			 },
		VkDeviceCreateFlags = {
			bits = "" },
		VkDeviceQueueCreateFlags = {
			bits = "VkDeviceQueueCreateFlagBits" },
		VkDynamicState = {
			 },
		VkExternalMemoryFeatureFlags = {
			bits = "VkExternalMemoryFeatureFlagBits" },
		VkExternalMemoryHandleTypeFlagBits = {
			 },
		VkExternalMemoryHandleTypeFlags = {
			bits = "VkExternalMemoryHandleTypeFlagBits" },
		VkExternalSemaphoreFeatureFlags = {
			bits = "VkExternalSemaphoreFeatureFlagBits" },
		VkExternalSemaphoreHandleTypeFlagBits = {
			 },
		VkExternalSemaphoreHandleTypeFlags = {
			bits = "VkExternalSemaphoreHandleTypeFlagBits" },
		VkFenceCreateFlags = {
			bits = "VkFenceCreateFlagBits" },
		VkFormat = {
			 },
		VkFormatFeatureFlags = {
			bits = "VkFormatFeatureFlagBits" },
		VkFramebufferCreateFlags = {
			bits = "VkFramebufferCreateFlagBits" },
		VkFrontFace = {
			 },
		VkImageAspectFlags = {
			bits = "VkImageAspectFlagBits" },
		VkImageCreateFlags = {
			bits = "VkImageCreateFlagBits" },
		VkImageLayout = {
			 },
		VkImageTiling = {
			 },
		VkImageType = {
			 },
		VkImageUsageFlags = {
			bits = "VkImageUsageFlagBits" },
		VkImageViewCreateFlags = {
			bits = "VkImageViewCreateFlagBits" },
		VkImageViewType = {
			 },
		VkIndexType = {
			 },
		VkInstanceCreateFlags = {
			bits = "VkInstanceCreateFlagBits" },
		VkLogicOp = {
			 },
		VkMemoryHeapFlags = {
			bits = "VkMemoryHeapFlagBits" },
		VkMemoryMapFlags = {
			bits = "VkMemoryMapFlagBits" },
		VkMemoryPropertyFlags = {
			bits = "VkMemoryPropertyFlagBits" },
		VkPhysicalDeviceType = {
			 },
		VkPipelineBindPoint = {
			 },
		VkPipelineColorBlendStateCreateFlags = {
			bits = "" },
		VkPipelineCreateFlags = {
			bits = "VkPipelineCreateFlagBits" },
		VkPipelineDepthStencilStateCreateFlags = {
			bits = "" },
		VkPipelineDynamicStateCreateFlags = {
			bits = "" },
		VkPipelineInputAssemblyStateCreateFlags = {
			bits = "" },
		VkPipelineLayoutCreateFlags = {
			bits = "VkPipelineLayoutCreateFlagBits" },
		VkPipelineMultisampleStateCreateFlags = {
			bits = "" },
		VkPipelineRasterizationStateCreateFlags = {
			bits = "" },
		VkPipelineShaderStageCreateFlags = {
			bits = "VkPipelineShaderStageCreateFlagBits" },
		VkPipelineStageFlags = {
			bits = "VkPipelineStageFlagBits" },
		VkPipelineVertexInputStateCreateFlags = {
			bits = "" },
		VkPipelineViewportStateCreateFlags = {
			bits = "" },
		VkPolygonMode = {
			 },
		VkPrimitiveTopology = {
			 },
		VkQueueFlags = {
			bits = "VkQueueFlagBits" },
		VkRenderPassCreateFlags = {
			bits = "VkRenderPassCreateFlagBits" },
		VkSampleCountFlagBits = {
			 },
		VkSampleCountFlags = {
			bits = "VkSampleCountFlagBits" },
		VkSemaphoreCreateFlags = {
			bits = "" },
		VkShaderModuleCreateFlags = {
			bits = "" },
		VkShaderStageFlagBits = {
			 },
		VkShaderStageFlags = {
			bits = "VkShaderStageFlagBits" },
		VkSharingMode = {
			 },
		VkStencilOp = {
			 },
		VkStructureType = {
			 },
		VkSubpassContents = {
			 },
		VkSubpassDescriptionFlags = {
			bits = "VkSubpassDescriptionFlagBits" } },
	handles = {
		VkBuffer = "VkDevice",
		VkCommandBuffer = "VkCommandPool",
		VkCommandPool = "VkDevice",
		VkDescriptorPool = "VkDevice",
		VkDescriptorSet = "VkDescriptorPool",
		VkDescriptorSetLayout = "VkDevice",
		VkDevice = "VkPhysicalDevice",
		VkDeviceMemory = "VkDevice",
		VkFence = "VkDevice",
		VkFramebuffer = "VkDevice",
		VkImage = "VkDevice",
		VkImageView = "VkDevice",
		VkInstance = "",
		VkPhysicalDevice = "VkInstance",
		VkPipeline = "VkDevice",
		VkPipelineLayout = "VkDevice",
		VkQueue = "VkDevice",
		VkRenderPass = "VkDevice",
		VkSampler = "VkDevice",
		VkSemaphore = "VkDevice",
		VkShaderModule = "VkDevice" },
	plain = {
		VkAccessFlags = "VkFlags",
		VkAttachmentDescriptionFlags = "VkFlags",
		VkBool32 = "uint32_t",
		VkBufferCreateFlags = "VkFlags",
		VkBufferUsageFlags = "VkFlags",
		VkColorComponentFlags = "VkFlags",
		VkCommandBufferUsageFlags = "VkFlags",
		VkCommandPoolCreateFlags = "VkFlags",
		VkCullModeFlags = "VkFlags",
		VkDependencyFlags = "VkFlags",
		VkDescriptorPoolCreateFlags = "VkFlags",
		VkDescriptorSetLayoutCreateFlags = "VkFlags",
		VkDeviceCreateFlags = "VkFlags",
		VkDeviceQueueCreateFlags = "VkFlags",
		VkDeviceSize = "uint64_t",
		VkExternalMemoryFeatureFlags = "VkFlags",
		VkExternalMemoryHandleTypeFlags = "VkFlags",
		VkExternalSemaphoreFeatureFlags = "VkFlags",
		VkExternalSemaphoreHandleTypeFlags = "VkFlags",
		VkFenceCreateFlags = "VkFlags",
		VkFormatFeatureFlags = "VkFlags",
		VkFramebufferCreateFlags = "VkFlags",
		VkImageAspectFlags = "VkFlags",
		VkImageCreateFlags = "VkFlags",
		VkImageUsageFlags = "VkFlags",
		VkImageViewCreateFlags = "VkFlags",
		VkInstanceCreateFlags = "VkFlags",
		VkMemoryHeapFlags = "VkFlags",
		VkMemoryMapFlags = "VkFlags",
		VkMemoryPropertyFlags = "VkFlags",
		VkPipelineColorBlendStateCreateFlags = "VkFlags",
		VkPipelineCreateFlags = "VkFlags",
		VkPipelineDepthStencilStateCreateFlags = "VkFlags",
		VkPipelineDynamicStateCreateFlags = "VkFlags",
		VkPipelineInputAssemblyStateCreateFlags = "VkFlags",
		VkPipelineLayoutCreateFlags = "VkFlags",
		VkPipelineMultisampleStateCreateFlags = "VkFlags",
		VkPipelineRasterizationStateCreateFlags = "VkFlags",
		VkPipelineShaderStageCreateFlags = "VkFlags",
		VkPipelineStageFlags = "VkFlags",
		VkPipelineVertexInputStateCreateFlags = "VkFlags",
		VkPipelineViewportStateCreateFlags = "VkFlags",
		VkQueueFlags = "VkFlags",
		VkRenderPassCreateFlags = "VkFlags",
		VkSampleCountFlags = "VkFlags",
		VkSemaphoreCreateFlags = "VkFlags",
		VkShaderModuleCreateFlags = "VkFlags",
		VkShaderStageFlags = "VkFlags",
		VkSubpassDescriptionFlags = "VkFlags" },
	structs = {
		VkApplicationInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_APPLICATION_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = true, len = "null-terminated", name = "pApplicationName", optional = "true", stars = 1, type = "char" }, { const = false, name = "applicationVersion", stars = 0, type = "uint32_t" }, { const = true, len = "null-terminated", name = "pEngineName", optional = "true", stars = 1, type = "char" }, { const = false, name = "engineVersion", stars = 0, type = "uint32_t" }, { const = false, name = "apiVersion", stars = 0, type = "uint32_t" } } },
		VkAttachmentDescription = {
			members = { { const = false, name = "flags", optional = "true", stars = 0, type = "VkAttachmentDescriptionFlags" }, { const = false, name = "format", stars = 0, type = "VkFormat" }, { const = false, name = "samples", stars = 0, type = "VkSampleCountFlagBits" }, { const = false, name = "loadOp", stars = 0, type = "VkAttachmentLoadOp" }, { const = false, name = "storeOp", stars = 0, type = "VkAttachmentStoreOp" }, { const = false, name = "stencilLoadOp", stars = 0, type = "VkAttachmentLoadOp" }, { const = false, name = "stencilStoreOp", stars = 0, type = "VkAttachmentStoreOp" }, { const = false, name = "initialLayout", stars = 0, type = "VkImageLayout" }, { const = false, name = "finalLayout", stars = 0, type = "VkImageLayout" } } },
		VkAttachmentReference = {
			members = { { const = false, name = "attachment", stars = 0, type = "uint32_t" }, { const = false, name = "layout", stars = 0, type = "VkImageLayout" } } },
		VkBufferCreateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_BUFFER_CREATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "flags", optional = "true", stars = 0, type = "VkBufferCreateFlags" }, { const = false, name = "size", stars = 0, type = "VkDeviceSize" }, { const = false, free = true, name = "usage", stars = 0, type = "VkBufferUsageFlags" }, { const = false, name = "sharingMode", stars = 0, type = "VkSharingMode" }, { const = false, name = "queueFamilyIndexCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, free = true, len = "queueFamilyIndexCount", name = "pQueueFamilyIndices", stars = 1, type = "uint32_t" } } },
		VkBufferImageCopy = {
			members = { { const = false, name = "bufferOffset", stars = 0, type = "VkDeviceSize" }, { const = false, name = "bufferRowLength", stars = 0, type = "uint32_t" }, { const = false, name = "bufferImageHeight", stars = 0, type = "uint32_t" }, { const = false, name = "imageSubresource", stars = 0, type = "VkImageSubresourceLayers" }, { const = false, name = "imageOffset", stars = 0, type = "VkOffset3D" }, { const = false, name = "imageExtent", stars = 0, type = "VkExtent3D" } } },
		VkBufferMemoryBarrier = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_BUFFER_MEMORY_BARRIER" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, free = true, name = "srcAccessMask", stars = 0, type = "VkAccessFlags" }, { const = false, free = true, name = "dstAccessMask", stars = 0, type = "VkAccessFlags" }, { const = false, name = "srcQueueFamilyIndex", stars = 0, type = "uint32_t" }, { const = false, name = "dstQueueFamilyIndex", stars = 0, type = "uint32_t" }, { const = false, name = "buffer", stars = 0, type = "VkBuffer" }, { const = false, name = "offset", stars = 0, type = "VkDeviceSize" }, { const = false, name = "size", stars = 0, type = "VkDeviceSize" } } },
		VkCommandBufferAllocateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_COMMAND_BUFFER_ALLOCATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "commandPool", stars = 0, sync = "true", type = "VkCommandPool" }, { const = false, name = "level", stars = 0, type = "VkCommandBufferLevel" }, { const = false, name = "commandBufferCount", stars = 0, type = "uint32_t" } } },
		VkCommandBufferBeginInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_COMMAND_BUFFER_BEGIN_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "flags", optional = "true", stars = 0, type = "VkCommandBufferUsageFlags" }, { const = true, free = true, name = "pInheritanceInfo", optional = "true", stars = 1, type = "VkCommandBufferInheritanceInfo" } } },
		VkCommandPoolCreateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_COMMAND_POOL_CREATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "flags", optional = "true", stars = 0, type = "VkCommandPoolCreateFlags" }, { const = false, name = "queueFamilyIndex", stars = 0, type = "uint32_t" } } },
		VkComponentMapping = {
			members = { { const = false, name = "r", stars = 0, type = "VkComponentSwizzle" }, { const = false, name = "g", stars = 0, type = "VkComponentSwizzle" }, { const = false, name = "b", stars = 0, type = "VkComponentSwizzle" }, { const = false, name = "a", stars = 0, type = "VkComponentSwizzle" } } },
		VkDescriptorBufferInfo = {
			members = { { const = false, name = "buffer", optional = "true", stars = 0, type = "VkBuffer" }, { const = false, name = "offset", stars = 0, type = "VkDeviceSize" }, { const = false, name = "range", stars = 0, type = "VkDeviceSize" } } },
		VkDescriptorImageInfo = {
			members = { { const = false, free = true, name = "sampler", stars = 0, type = "VkSampler" }, { const = false, free = true, name = "imageView", stars = 0, type = "VkImageView" }, { const = false, free = true, name = "imageLayout", stars = 0, type = "VkImageLayout" } } },
		VkDescriptorPoolCreateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_DESCRIPTOR_POOL_CREATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "flags", optional = "true", stars = 0, type = "VkDescriptorPoolCreateFlags" }, { const = false, name = "maxSets", stars = 0, type = "uint32_t" }, { const = false, name = "poolSizeCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, len = "poolSizeCount", name = "pPoolSizes", stars = 1, type = "VkDescriptorPoolSize" } } },
		VkDescriptorPoolSize = {
			members = { { const = false, name = "type", stars = 0, type = "VkDescriptorType" }, { const = false, name = "descriptorCount", stars = 0, type = "uint32_t" } } },
		VkDescriptorSetAllocateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_DESCRIPTOR_SET_ALLOCATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "descriptorPool", stars = 0, sync = "true", type = "VkDescriptorPool" }, { const = false, name = "descriptorSetCount", stars = 0, type = "uint32_t" }, { const = true, len = "descriptorSetCount", name = "pSetLayouts", stars = 1, type = "VkDescriptorSetLayout" } } },
		VkDescriptorSetLayoutBinding = {
			members = { { const = false, name = "binding", stars = 0, type = "uint32_t" }, { const = false, name = "descriptorType", stars = 0, type = "VkDescriptorType" }, { const = false, name = "descriptorCount", optional = "true", stars = 0, type = "uint32_t" }, { const = false, free = true, name = "stageFlags", stars = 0, type = "VkShaderStageFlags" }, { const = true, free = true, len = "descriptorCount", name = "pImmutableSamplers", optional = "true", stars = 1, type = "VkSampler" } } },
		VkDescriptorSetLayoutCreateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_DESCRIPTOR_SET_LAYOUT_CREATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "flags", optional = "true", stars = 0, type = "VkDescriptorSetLayoutCreateFlags" }, { const = false, name = "bindingCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, len = "bindingCount", name = "pBindings", stars = 1, type = "VkDescriptorSetLayoutBinding" } } },
		VkDeviceCreateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_DEVICE_CREATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "flags", optional = "true", stars = 0, type = "VkDeviceCreateFlags" }, { const = false, name = "queueCreateInfoCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, len = "queueCreateInfoCount", name = "pQueueCreateInfos", stars = 1, type = "VkDeviceQueueCreateInfo" }, { const = false, free = true, name = "enabledLayerCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, free = true, len = "enabledLayerCount,null-terminated", name = "ppEnabledLayerNames", stars = 2, type = "char" }, { const = false, name = "enabledExtensionCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, len = "enabledExtensionCount,null-terminated", name = "ppEnabledExtensionNames", stars = 2, type = "char" }, { const = true, name = "pEnabledFeatures", optional = "true", stars = 1, type = "VkPhysicalDeviceFeatures" } } },
		VkDeviceQueueCreateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_DEVICE_QUEUE_CREATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "flags", optional = "true", stars = 0, type = "VkDeviceQueueCreateFlags" }, { const = false, name = "queueFamilyIndex", stars = 0, type = "uint32_t" }, { const = false, name = "queueCount", stars = 0, type = "uint32_t" }, { const = true, len = "queueCount", name = "pQueuePriorities", stars = 1, type = "float" } } },
		VkDrmFormatModifierPropertiesEXT = {
			given_back = true,
			members = { { const = false, name = "drmFormatModifier", stars = 0, type = "uint64_t" }, { const = false, name = "drmFormatModifierPlaneCount", stars = 0, type = "uint32_t" }, { const = false, name = "drmFormatModifierTilingFeatures", stars = 0, type = "VkFormatFeatureFlags" } } },
		VkDrmFormatModifierPropertiesListEXT = {
			given_back = true,
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_DRM_FORMAT_MODIFIER_PROPERTIES_LIST_EXT" }, { const = false, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "drmFormatModifierCount", optional = "true", stars = 0, type = "uint32_t" }, { const = false, len = "drmFormatModifierCount", name = "pDrmFormatModifierProperties", optional = "true", stars = 1, type = "VkDrmFormatModifierPropertiesEXT" } } },
		VkExportMemoryAllocateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_EXPORT_MEMORY_ALLOCATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "handleTypes", optional = "true", stars = 0, type = "VkExternalMemoryHandleTypeFlags" } } },
		VkExportSemaphoreCreateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_EXPORT_SEMAPHORE_CREATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "handleTypes", optional = "true", stars = 0, type = "VkExternalSemaphoreHandleTypeFlags" } } },
		VkExtensionProperties = {
			given_back = true,
			members = { { const = false, count = "VK_MAX_EXTENSION_NAME_SIZE", len = "null-terminated", name = "extensionName", stars = 0, type = "char" }, { const = false, name = "specVersion", stars = 0, type = "uint32_t" } } },
		VkExtent2D = {
			members = { { const = false, name = "width", stars = 0, type = "uint32_t" }, { const = false, name = "height", stars = 0, type = "uint32_t" } } },
		VkExtent3D = {
			members = { { const = false, name = "width", stars = 0, type = "uint32_t" }, { const = false, name = "height", stars = 0, type = "uint32_t" }, { const = false, name = "depth", stars = 0, type = "uint32_t" } } },
		VkExternalImageFormatProperties = {
			given_back = true,
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_EXTERNAL_IMAGE_FORMAT_PROPERTIES" }, { const = false, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "externalMemoryProperties", stars = 0, type = "VkExternalMemoryProperties" } } },
		VkExternalMemoryImageCreateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_EXTERNAL_MEMORY_IMAGE_CREATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "handleTypes", optional = "true", stars = 0, type = "VkExternalMemoryHandleTypeFlags" } } },
		VkExternalMemoryProperties = {
			given_back = true,
			members = { { const = false, name = "externalMemoryFeatures", stars = 0, type = "VkExternalMemoryFeatureFlags" }, { const = false, name = "exportFromImportedHandleTypes", optional = "true", stars = 0, type = "VkExternalMemoryHandleTypeFlags" }, { const = false, name = "compatibleHandleTypes", stars = 0, type = "VkExternalMemoryHandleTypeFlags" } } },
		VkExternalSemaphoreProperties = {
			given_back = true,
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_EXTERNAL_SEMAPHORE_PROPERTIES" }, { const = false, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "exportFromImportedHandleTypes", stars = 0, type = "VkExternalSemaphoreHandleTypeFlags" }, { const = false, name = "compatibleHandleTypes", stars = 0, type = "VkExternalSemaphoreHandleTypeFlags" }, { const = false, name = "externalSemaphoreFeatures", optional = "true", stars = 0, type = "VkExternalSemaphoreFeatureFlags" } } },
		VkFenceCreateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_FENCE_CREATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "flags", optional = "true", stars = 0, type = "VkFenceCreateFlags" } } },
		VkFormatProperties = {
			given_back = true,
			members = { { const = false, name = "linearTilingFeatures", optional = "true", stars = 0, type = "VkFormatFeatureFlags" }, { const = false, name = "optimalTilingFeatures", optional = "true", stars = 0, type = "VkFormatFeatureFlags" }, { const = false, name = "bufferFeatures", optional = "true", stars = 0, type = "VkFormatFeatureFlags" } } },
		VkFormatProperties2 = {
			given_back = true,
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_FORMAT_PROPERTIES_2" }, { const = false, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "formatProperties", stars = 0, type = "VkFormatProperties" } } },
		VkFramebufferCreateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_FRAMEBUFFER_CREATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "flags", optional = "true", stars = 0, type = "VkFramebufferCreateFlags" }, { const = false, name = "renderPass", stars = 0, type = "VkRenderPass" }, { const = false, name = "attachmentCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, free = true, len = "attachmentCount", name = "pAttachments", stars = 1, type = "VkImageView" }, { const = false, name = "width", stars = 0, type = "uint32_t" }, { const = false, name = "height", stars = 0, type = "uint32_t" }, { const = false, name = "layers", stars = 0, type = "uint32_t" } } },
		VkGraphicsPipelineCreateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_GRAPHICS_PIPELINE_CREATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, free = true, name = "flags", optional = "true", stars = 0, type = "VkPipelineCreateFlags" }, { const = false, free = true, name = "stageCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, free = true, len = "stageCount", name = "pStages", optional = "true", stars = 1, type = "VkPipelineShaderStageCreateInfo" }, { const = true, free = true, name = "pVertexInputState", optional = "true", stars = 1, type = "VkPipelineVertexInputStateCreateInfo" }, { const = true, free = true, name = "pInputAssemblyState", optional = "true", stars = 1, type = "VkPipelineInputAssemblyStateCreateInfo" }, { const = true, free = true, name = "pTessellationState", optional = "true", stars = 1, type = "VkPipelineTessellationStateCreateInfo" }, { const = true, free = true, name = "pViewportState", optional = "true", stars = 1, type = "VkPipelineViewportStateCreateInfo" }, { const = true, free = true, name = "pRasterizationState", optional = "true", stars = 1, type = "VkPipelineRasterizationStateCreateInfo" }, { const = true, free = true, name = "pMultisampleState", optional = "true", stars = 1, type = "VkPipelineMultisampleStateCreateInfo" }, { const = true, free = true, name = "pDepthStencilState", optional = "true", stars = 1, type = "VkPipelineDepthStencilStateCreateInfo" }, { const = true, free = true, name = "pColorBlendState", optional = "true", stars = 1, type = "VkPipelineColorBlendStateCreateInfo" }, { const = true, name = "pDynamicState", optional = "true", stars = 1, type = "VkPipelineDynamicStateCreateInfo" }, { const = false, free = true, name = "layout", optional = "true", stars = 0, type = "VkPipelineLayout" }, { const = false, free = true, name = "renderPass", optional = "true", stars = 0, type = "VkRenderPass" }, { const = false, free = true, name = "subpass", stars = 0, type = "uint32_t" }, { const = false, free = true, name = "basePipelineHandle", optional = "true", stars = 0, type = "VkPipeline" }, { const = false, name = "basePipelineIndex", stars = 0, type = "int32_t" } } },
		VkImageCopy = {
			members = { { const = false, name = "srcSubresource", stars = 0, type = "VkImageSubresourceLayers" }, { const = false, name = "srcOffset", stars = 0, type = "VkOffset3D" }, { const = false, name = "dstSubresource", stars = 0, type = "VkImageSubresourceLayers" }, { const = false, name = "dstOffset", stars = 0, type = "VkOffset3D" }, { const = false, name = "extent", stars = 0, type = "VkExtent3D" } } },
		VkImageCreateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_IMAGE_CREATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "flags", optional = "true", stars = 0, type = "VkImageCreateFlags" }, { const = false, name = "imageType", stars = 0, type = "VkImageType" }, { const = false, name = "format", stars = 0, type = "VkFormat" }, { const = false, name = "extent", stars = 0, type = "VkExtent3D" }, { const = false, name = "mipLevels", stars = 0, type = "uint32_t" }, { const = false, name = "arrayLayers", stars = 0, type = "uint32_t" }, { const = false, name = "samples", stars = 0, type = "VkSampleCountFlagBits" }, { const = false, name = "tiling", stars = 0, type = "VkImageTiling" }, { const = false, name = "usage", stars = 0, type = "VkImageUsageFlags" }, { const = false, name = "sharingMode", stars = 0, type = "VkSharingMode" }, { const = false, name = "queueFamilyIndexCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, free = true, len = "queueFamilyIndexCount", name = "pQueueFamilyIndices", stars = 1, type = "uint32_t" }, { const = false, name = "initialLayout", stars = 0, type = "VkImageLayout" } } },
		VkImageDrmFormatModifierListCreateInfoEXT = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_IMAGE_DRM_FORMAT_MODIFIER_LIST_CREATE_INFO_EXT" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "drmFormatModifierCount", stars = 0, type = "uint32_t" }, { const = true, len = "drmFormatModifierCount", name = "pDrmFormatModifiers", stars = 1, type = "uint64_t" } } },
		VkImageDrmFormatModifierPropertiesEXT = {
			given_back = true,
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_IMAGE_DRM_FORMAT_MODIFIER_PROPERTIES_EXT" }, { const = false, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "drmFormatModifier", stars = 0, type = "uint64_t" } } },
		VkImageFormatProperties = {
			given_back = true,
			members = { { const = false, name = "maxExtent", stars = 0, type = "VkExtent3D" }, { const = false, name = "maxMipLevels", stars = 0, type = "uint32_t" }, { const = false, name = "maxArrayLayers", stars = 0, type = "uint32_t" }, { const = false, name = "sampleCounts", optional = "true", stars = 0, type = "VkSampleCountFlags" }, { const = false, name = "maxResourceSize", stars = 0, type = "VkDeviceSize" } } },
		VkImageFormatProperties2 = {
			given_back = true,
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_IMAGE_FORMAT_PROPERTIES_2" }, { const = false, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "imageFormatProperties", stars = 0, type = "VkImageFormatProperties" } } },
		VkImageMemoryBarrier = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_IMAGE_MEMORY_BARRIER" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, free = true, name = "srcAccessMask", stars = 0, type = "VkAccessFlags" }, { const = false, free = true, name = "dstAccessMask", stars = 0, type = "VkAccessFlags" }, { const = false, name = "oldLayout", stars = 0, type = "VkImageLayout" }, { const = false, name = "newLayout", stars = 0, type = "VkImageLayout" }, { const = false, name = "srcQueueFamilyIndex", stars = 0, type = "uint32_t" }, { const = false, name = "dstQueueFamilyIndex", stars = 0, type = "uint32_t" }, { const = false, name = "image", stars = 0, type = "VkImage" }, { const = false, name = "subresourceRange", stars = 0, type = "VkImageSubresourceRange" } } },
		VkImageSubresource = {
			members = { { const = false, name = "aspectMask", stars = 0, type = "VkImageAspectFlags" }, { const = false, name = "mipLevel", stars = 0, type = "uint32_t" }, { const = false, name = "arrayLayer", stars = 0, type = "uint32_t" } } },
		VkImageSubresourceLayers = {
			members = { { const = false, name = "aspectMask", stars = 0, type = "VkImageAspectFlags" }, { const = false, name = "mipLevel", stars = 0, type = "uint32_t" }, { const = false, name = "baseArrayLayer", stars = 0, type = "uint32_t" }, { const = false, name = "layerCount", stars = 0, type = "uint32_t" } } },
		VkImageSubresourceRange = {
			members = { { const = false, name = "aspectMask", stars = 0, type = "VkImageAspectFlags" }, { const = false, name = "baseMipLevel", stars = 0, type = "uint32_t" }, { const = false, name = "levelCount", stars = 0, type = "uint32_t" }, { const = false, name = "baseArrayLayer", stars = 0, type = "uint32_t" }, { const = false, name = "layerCount", stars = 0, type = "uint32_t" } } },
		VkImageViewCreateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_IMAGE_VIEW_CREATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "flags", optional = "true", stars = 0, type = "VkImageViewCreateFlags" }, { const = false, name = "image", stars = 0, type = "VkImage" }, { const = false, name = "viewType", stars = 0, type = "VkImageViewType" }, { const = false, name = "format", stars = 0, type = "VkFormat" }, { const = false, name = "components", stars = 0, type = "VkComponentMapping" }, { const = false, name = "subresourceRange", stars = 0, type = "VkImageSubresourceRange" } } },
		VkInstanceCreateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "flags", optional = "true", stars = 0, type = "VkInstanceCreateFlags" }, { const = true, name = "pApplicationInfo", optional = "true", stars = 1, type = "VkApplicationInfo" }, { const = false, name = "enabledLayerCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, len = "enabledLayerCount,null-terminated", name = "ppEnabledLayerNames", stars = 2, type = "char" }, { const = false, name = "enabledExtensionCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, len = "enabledExtensionCount,null-terminated", name = "ppEnabledExtensionNames", stars = 2, type = "char" } } },
		VkMemoryAllocateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "allocationSize", stars = 0, type = "VkDeviceSize" }, { const = false, name = "memoryTypeIndex", stars = 0, type = "uint32_t" } } },
		VkMemoryDedicatedAllocateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_MEMORY_DEDICATED_ALLOCATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "image", optional = "true", stars = 0, type = "VkImage" }, { const = false, name = "buffer", optional = "true", stars = 0, type = "VkBuffer" } } },
		VkMemoryGetFdInfoKHR = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_MEMORY_GET_FD_INFO_KHR" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "memory", stars = 0, type = "VkDeviceMemory" }, { const = false, name = "handleType", stars = 0, type = "VkExternalMemoryHandleTypeFlagBits" } } },
		VkMemoryHeap = {
			given_back = true,
			members = { { const = false, name = "size", stars = 0, type = "VkDeviceSize" }, { const = false, name = "flags", optional = "true", stars = 0, type = "VkMemoryHeapFlags" } } },
		VkMemoryRequirements = {
			given_back = true,
			members = { { const = false, name = "size", stars = 0, type = "VkDeviceSize" }, { const = false, name = "alignment", stars = 0, type = "VkDeviceSize" }, { const = false, name = "memoryTypeBits", stars = 0, type = "uint32_t" } } },
		VkMemoryType = {
			given_back = true,
			members = { { const = false, name = "propertyFlags", optional = "true", stars = 0, type = "VkMemoryPropertyFlags" }, { const = false, name = "heapIndex", stars = 0, type = "uint32_t" } } },
		VkOffset2D = {
			members = { { const = false, name = "x", stars = 0, type = "int32_t" }, { const = false, name = "y", stars = 0, type = "int32_t" } } },
		VkOffset3D = {
			members = { { const = false, name = "x", stars = 0, type = "int32_t" }, { const = false, name = "y", stars = 0, type = "int32_t" }, { const = false, name = "z", stars = 0, type = "int32_t" } } },
		VkPhysicalDeviceDrmPropertiesEXT = {
			given_back = true,
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_DRM_PROPERTIES_EXT" }, { const = false, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "hasPrimary", stars = 0, type = "VkBool32" }, { const = false, name = "hasRender", stars = 0, type = "VkBool32" }, { const = false, name = "primaryMajor", stars = 0, type = "int64_t" }, { const = false, name = "primaryMinor", stars = 0, type = "int64_t" }, { const = false, name = "renderMajor", stars = 0, type = "int64_t" }, { const = false, name = "renderMinor", stars = 0, type = "int64_t" } } },
		VkPhysicalDeviceExternalImageFormatInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_EXTERNAL_IMAGE_FORMAT_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "handleType", optional = "true", stars = 0, type = "VkExternalMemoryHandleTypeFlagBits" } } },
		VkPhysicalDeviceExternalSemaphoreInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_EXTERNAL_SEMAPHORE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "handleType", stars = 0, type = "VkExternalSemaphoreHandleTypeFlagBits" } } },
		VkPhysicalDeviceFeatures = {
			members = { { const = false, name = "robustBufferAccess", stars = 0, type = "VkBool32" }, { const = false, name = "fullDrawIndexUint32", stars = 0, type = "VkBool32" }, { const = false, name = "imageCubeArray", stars = 0, type = "VkBool32" }, { const = false, name = "independentBlend", stars = 0, type = "VkBool32" }, { const = false, name = "geometryShader", stars = 0, type = "VkBool32" }, { const = false, name = "tessellationShader", stars = 0, type = "VkBool32" }, { const = false, name = "sampleRateShading", stars = 0, type = "VkBool32" }, { const = false, name = "dualSrcBlend", stars = 0, type = "VkBool32" }, { const = false, name = "logicOp", stars = 0, type = "VkBool32" }, { const = false, name = "multiDrawIndirect", stars = 0, type = "VkBool32" }, { const = false, name = "drawIndirectFirstInstance", stars = 0, type = "VkBool32" }, { const = false, name = "depthClamp", stars = 0, type = "VkBool32" }, { const = false, name = "depthBiasClamp", stars = 0, type = "VkBool32" }, { const = false, name = "fillModeNonSolid", stars = 0, type = "VkBool32" }, { const = false, name = "depthBounds", stars = 0, type = "VkBool32" }, { const = false, name = "wideLines", stars = 0, type = "VkBool32" }, { const = false, name = "largePoints", stars = 0, type = "VkBool32" }, { const = false, name = "alphaToOne", stars = 0, type = "VkBool32" }, { const = false, name = "multiViewport", stars = 0, type = "VkBool32" }, { const = false, name = "samplerAnisotropy", stars = 0, type = "VkBool32" }, { const = false, name = "textureCompressionETC2", stars = 0, type = "VkBool32" }, { const = false, name = "textureCompressionASTC_LDR", stars = 0, type = "VkBool32" }, { const = false, name = "textureCompressionBC", stars = 0, type = "VkBool32" }, { const = false, name = "occlusionQueryPrecise", stars = 0, type = "VkBool32" }, { const = false, name = "pipelineStatisticsQuery", stars = 0, type = "VkBool32" }, { const = false, name = "vertexPipelineStoresAndAtomics", stars = 0, type = "VkBool32" }, { const = false, name = "fragmentStoresAndAtomics", stars = 0, type = "VkBool32" }, { const = false, name = "shaderTessellationAndGeometryPointSize", stars = 0, type = "VkBool32" }, { const = false, name = "shaderImageGatherExtended", stars = 0, type = "VkBool32" }, { const = false, name = "shaderStorageImageExtendedFormats", stars = 0, type = "VkBool32" }, { const = false, name = "shaderStorageImageMultisample", stars = 0, type = "VkBool32" }, { const = false, name = "shaderStorageImageReadWithoutFormat", stars = 0, type = "VkBool32" }, { const = false, name = "shaderStorageImageWriteWithoutFormat", stars = 0, type = "VkBool32" }, { const = false, name = "shaderUniformBufferArrayDynamicIndexing", stars = 0, type = "VkBool32" }, { const = false, name = "shaderSampledImageArrayDynamicIndexing", stars = 0, type = "VkBool32" }, { const = false, name = "shaderStorageBufferArrayDynamicIndexing", stars = 0, type = "VkBool32" }, { const = false, name = "shaderStorageImageArrayDynamicIndexing", stars = 0, type = "VkBool32" }, { const = false, name = "shaderClipDistance", stars = 0, type = "VkBool32" }, { const = false, name = "shaderCullDistance", stars = 0, type = "VkBool32" }, { const = false, name = "shaderFloat64", stars = 0, type = "VkBool32" }, { const = false, name = "shaderInt64", stars = 0, type = "VkBool32" }, { const = false, name = "shaderInt16", stars = 0, type = "VkBool32" }, { const = false, name = "shaderResourceResidency", stars = 0, type = "VkBool32" }, { const = false, name = "shaderResourceMinLod", stars = 0, type = "VkBool32" }, { const = false, name = "sparseBinding", stars = 0, type = "VkBool32" }, { const = false, name = "sparseResidencyBuffer", stars = 0, type = "VkBool32" }, { const = false, name = "sparseResidencyImage2D", stars = 0, type = "VkBool32" }, { const = false, name = "sparseResidencyImage3D", stars = 0, type = "VkBool32" }, { const = false, name = "sparseResidency2Samples", stars = 0, type = "VkBool32" }, { const = false, name = "sparseResidency4Samples", stars = 0, type = "VkBool32" }, { const = false, name = "sparseResidency8Samples", stars = 0, type = "VkBool32" }, { const = false, name = "sparseResidency16Samples", stars = 0, type = "VkBool32" }, { const = false, name = "sparseResidencyAliased", stars = 0, type = "VkBool32" }, { const = false, name = "variableMultisampleRate", stars = 0, type = "VkBool32" }, { const = false, name = "inheritedQueries", stars = 0, type = "VkBool32" } } },
		VkPhysicalDeviceImageDrmFormatModifierInfoEXT = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_IMAGE_DRM_FORMAT_MODIFIER_INFO_EXT" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "drmFormatModifier", stars = 0, type = "uint64_t" }, { const = false, name = "sharingMode", stars = 0, type = "VkSharingMode" }, { const = false, name = "queueFamilyIndexCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, free = true, len = "queueFamilyIndexCount", name = "pQueueFamilyIndices", stars = 1, type = "uint32_t" } } },
		VkPhysicalDeviceImageFormatInfo2 = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_IMAGE_FORMAT_INFO_2" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "format", stars = 0, type = "VkFormat" }, { const = false, name = "type", stars = 0, type = "VkImageType" }, { const = false, name = "tiling", stars = 0, type = "VkImageTiling" }, { const = false, name = "usage", stars = 0, type = "VkImageUsageFlags" }, { const = false, name = "flags", optional = "true", stars = 0, type = "VkImageCreateFlags" } } },
		VkPhysicalDeviceLimits = {
			given_back = true,
			members = { { const = false, name = "maxImageDimension1D", stars = 0, type = "uint32_t" }, { const = false, name = "maxImageDimension2D", stars = 0, type = "uint32_t" }, { const = false, name = "maxImageDimension3D", stars = 0, type = "uint32_t" }, { const = false, name = "maxImageDimensionCube", stars = 0, type = "uint32_t" }, { const = false, name = "maxImageArrayLayers", stars = 0, type = "uint32_t" }, { const = false, name = "maxTexelBufferElements", stars = 0, type = "uint32_t" }, { const = false, name = "maxUniformBufferRange", stars = 0, type = "uint32_t" }, { const = false, name = "maxStorageBufferRange", stars = 0, type = "uint32_t" }, { const = false, name = "maxPushConstantsSize", stars = 0, type = "uint32_t" }, { const = false, name = "maxMemoryAllocationCount", stars = 0, type = "uint32_t" }, { const = false, name = "maxSamplerAllocationCount", stars = 0, type = "uint32_t" }, { const = false, name = "bufferImageGranularity", stars = 0, type = "VkDeviceSize" }, { const = false, name = "sparseAddressSpaceSize", stars = 0, type = "VkDeviceSize" }, { const = false, name = "maxBoundDescriptorSets", stars = 0, type = "uint32_t" }, { const = false, name = "maxPerStageDescriptorSamplers", stars = 0, type = "uint32_t" }, { const = false, name = "maxPerStageDescriptorUniformBuffers", stars = 0, type = "uint32_t" }, { const = false, name = "maxPerStageDescriptorStorageBuffers", stars = 0, type = "uint32_t" }, { const = false, name = "maxPerStageDescriptorSampledImages", stars = 0, type = "uint32_t" }, { const = false, name = "maxPerStageDescriptorStorageImages", stars = 0, type = "uint32_t" }, { const = false, name = "maxPerStageDescriptorInputAttachments", stars = 0, type = "uint32_t" }, { const = false, name = "maxPerStageResources", stars = 0, type = "uint32_t" }, { const = false, name = "maxDescriptorSetSamplers", stars = 0, type = "uint32_t" }, { const = false, name = "maxDescriptorSetUniformBuffers", stars = 0, type = "uint32_t" }, { const = false, name = "maxDescriptorSetUniformBuffersDynamic", stars = 0, type = "uint32_t" }, { const = false, name = "maxDescriptorSetStorageBuffers", stars = 0, type = "uint32_t" }, { const = false, name = "maxDescriptorSetStorageBuffersDynamic", stars = 0, type = "uint32_t" }, { const = false, name = "maxDescriptorSetSampledImages", stars = 0, type = "uint32_t" }, { const = false, name = "maxDescriptorSetStorageImages", stars = 0, type = "uint32_t" }, { const = false, name = "maxDescriptorSetInputAttachments", stars = 0, type = "uint32_t" }, { const = false, name = "maxVertexInputAttributes", stars = 0, type = "uint32_t" }, { const = false, name = "maxVertexInputBindings", stars = 0, type = "uint32_t" }, { const = false, name = "maxVertexInputAttributeOffset", stars = 0, type = "uint32_t" }, { const = false, name = "maxVertexInputBindingStride", stars = 0, type = "uint32_t" }, { const = false, name = "maxVertexOutputComponents", stars = 0, type = "uint32_t" }, { const = false, name = "maxTessellationGenerationLevel", stars = 0, type = "uint32_t" }, { const = false, name = "maxTessellationPatchSize", stars = 0, type = "uint32_t" }, { const = false, name = "maxTessellationControlPerVertexInputComponents", stars = 0, type = "uint32_t" }, { const = false, name = "maxTessellationControlPerVertexOutputComponents", stars = 0, type = "uint32_t" }, { const = false, name = "maxTessellationControlPerPatchOutputComponents", stars = 0, type = "uint32_t" }, { const = false, name = "maxTessellationControlTotalOutputComponents", stars = 0, type = "uint32_t" }, { const = false, name = "maxTessellationEvaluationInputComponents", stars = 0, type = "uint32_t" }, { const = false, name = "maxTessellationEvaluationOutputComponents", stars = 0, type = "uint32_t" }, { const = false, name = "maxGeometryShaderInvocations", stars = 0, type = "uint32_t" }, { const = false, name = "maxGeometryInputComponents", stars = 0, type = "uint32_t" }, { const = false, name = "maxGeometryOutputComponents", stars = 0, type = "uint32_t" }, { const = false, name = "maxGeometryOutputVertices", stars = 0, type = "uint32_t" }, { const = false, name = "maxGeometryTotalOutputComponents", stars = 0, type = "uint32_t" }, { const = false, name = "maxFragmentInputComponents", stars = 0, type = "uint32_t" }, { const = false, name = "maxFragmentOutputAttachments", stars = 0, type = "uint32_t" }, { const = false, name = "maxFragmentDualSrcAttachments", stars = 0, type = "uint32_t" }, { const = false, name = "maxFragmentCombinedOutputResources", stars = 0, type = "uint32_t" }, { const = false, name = "maxComputeSharedMemorySize", stars = 0, type = "uint32_t" }, { const = false, count = "3", name = "maxComputeWorkGroupCount", stars = 0, type = "uint32_t" }, { const = false, name = "maxComputeWorkGroupInvocations", stars = 0, type = "uint32_t" }, { const = false, count = "3", name = "maxComputeWorkGroupSize", stars = 0, type = "uint32_t" }, { const = false, name = "subPixelPrecisionBits", stars = 0, type = "uint32_t" }, { const = false, name = "subTexelPrecisionBits", stars = 0, type = "uint32_t" }, { const = false, name = "mipmapPrecisionBits", stars = 0, type = "uint32_t" }, { const = false, name = "maxDrawIndexedIndexValue", stars = 0, type = "uint32_t" }, { const = false, name = "maxDrawIndirectCount", stars = 0, type = "uint32_t" }, { const = false, name = "maxSamplerLodBias", stars = 0, type = "float" }, { const = false, name = "maxSamplerAnisotropy", stars = 0, type = "float" }, { const = false, name = "maxViewports", stars = 0, type = "uint32_t" }, { const = false, count = "2", name = "maxViewportDimensions", stars = 0, type = "uint32_t" }, { const = false, count = "2", name = "viewportBoundsRange", stars = 0, type = "float" }, { const = false, name = "viewportSubPixelBits", stars = 0, type = "uint32_t" }, { const = false, name = "minMemoryMapAlignment", stars = 0, type = "size_t" }, { const = false, name = "minTexelBufferOffsetAlignment", stars = 0, type = "VkDeviceSize" }, { const = false, name = "minUniformBufferOffsetAlignment", stars = 0, type = "VkDeviceSize" }, { const = false, name = "minStorageBufferOffsetAlignment", stars = 0, type = "VkDeviceSize" }, { const = false, name = "minTexelOffset", stars = 0, type = "int32_t" }, { const = false, name = "maxTexelOffset", stars = 0, type = "uint32_t" }, { const = false, name = "minTexelGatherOffset", stars = 0, type = "int32_t" }, { const = false, name = "maxTexelGatherOffset", stars = 0, type = "uint32_t" }, { const = false, name = "minInterpolationOffset", stars = 0, type = "float" }, { const = false, name = "maxInterpolationOffset", stars = 0, type = "float" }, { const = false, name = "subPixelInterpolationOffsetBits", stars = 0, type = "uint32_t" }, { const = false, name = "maxFramebufferWidth", stars = 0, type = "uint32_t" }, { const = false, name = "maxFramebufferHeight", stars = 0, type = "uint32_t" }, { const = false, name = "maxFramebufferLayers", stars = 0, type = "uint32_t" }, { const = false, name = "framebufferColorSampleCounts", optional = "true", stars = 0, type = "VkSampleCountFlags" }, { const = false, name = "framebufferDepthSampleCounts", optional = "true", stars = 0, type = "VkSampleCountFlags" }, { const = false, name = "framebufferStencilSampleCounts", optional = "true", stars = 0, type = "VkSampleCountFlags" }, { const = false, name = "framebufferNoAttachmentsSampleCounts", optional = "true", stars = 0, type = "VkSampleCountFlags" }, { const = false, name = "maxColorAttachments", stars = 0, type = "uint32_t" }, { const = false, name = "sampledImageColorSampleCounts", optional = "true", stars = 0, type = "VkSampleCountFlags" }, { const = false, name = "sampledImageIntegerSampleCounts", optional = "true", stars = 0, type = "VkSampleCountFlags" }, { const = false, name = "sampledImageDepthSampleCounts", optional = "true", stars = 0, type = "VkSampleCountFlags" }, { const = false, name = "sampledImageStencilSampleCounts", optional = "true", stars = 0, type = "VkSampleCountFlags" }, { const = false, name = "storageImageSampleCounts", optional = "true", stars = 0, type = "VkSampleCountFlags" }, { const = false, name = "maxSampleMaskWords", stars = 0, type = "uint32_t" }, { const = false, name = "timestampComputeAndGraphics", stars = 0, type = "VkBool32" }, { const = false, name = "timestampPeriod", stars = 0, type = "float" }, { const = false, name = "maxClipDistances", stars = 0, type = "uint32_t" }, { const = false, name = "maxCullDistances", stars = 0, type = "uint32_t" }, { const = false, name = "maxCombinedClipAndCullDistances", stars = 0, type = "uint32_t" }, { const = false, name = "discreteQueuePriorities", stars = 0, type = "uint32_t" }, { const = false, count = "2", name = "pointSizeRange", stars = 0, type = "float" }, { const = false, count = "2", name = "lineWidthRange", stars = 0, type = "float" }, { const = false, name = "pointSizeGranularity", stars = 0, type = "float" }, { const = false, name = "lineWidthGranularity", stars = 0, type = "float" }, { const = false, name = "strictLines", stars = 0, type = "VkBool32" }, { const = false, name = "standardSampleLocations", stars = 0, type = "VkBool32" }, { const = false, name = "optimalBufferCopyOffsetAlignment", stars = 0, type = "VkDeviceSize" }, { const = false, name = "optimalBufferCopyRowPitchAlignment", stars = 0, type = "VkDeviceSize" }, { const = false, name = "nonCoherentAtomSize", stars = 0, type = "VkDeviceSize" } } },
		VkPhysicalDeviceMemoryProperties = {
			given_back = true,
			members = { { const = false, name = "memoryTypeCount", stars = 0, type = "uint32_t" }, { const = false, count = "VK_MAX_MEMORY_TYPES", len = "memoryTypeCount", name = "memoryTypes", stars = 0, type = "VkMemoryType" }, { const = false, name = "memoryHeapCount", stars = 0, type = "uint32_t" }, { const = false, count = "VK_MAX_MEMORY_HEAPS", len = "memoryHeapCount", name = "memoryHeaps", stars = 0, type = "VkMemoryHeap" } } },
		VkPhysicalDeviceProperties = {
			given_back = true,
			members = { { const = false, name = "apiVersion", stars = 0, type = "uint32_t" }, { const = false, name = "driverVersion", stars = 0, type = "uint32_t" }, { const = false, name = "vendorID", stars = 0, type = "uint32_t" }, { const = false, name = "deviceID", stars = 0, type = "uint32_t" }, { const = false, name = "deviceType", stars = 0, type = "VkPhysicalDeviceType" }, { const = false, count = "VK_MAX_PHYSICAL_DEVICE_NAME_SIZE", len = "null-terminated", name = "deviceName", stars = 0, type = "char" }, { const = false, count = "VK_UUID_SIZE", name = "pipelineCacheUUID", stars = 0, type = "uint8_t" }, { const = false, name = "limits", stars = 0, type = "VkPhysicalDeviceLimits" }, { const = false, name = "sparseProperties", stars = 0, type = "VkPhysicalDeviceSparseProperties" } } },
		VkPhysicalDeviceProperties2 = {
			given_back = true,
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_PROPERTIES_2" }, { const = false, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "properties", stars = 0, type = "VkPhysicalDeviceProperties" } } },
		VkPhysicalDeviceSparseProperties = {
			given_back = true,
			members = { { const = false, name = "residencyStandard2DBlockShape", stars = 0, type = "VkBool32" }, { const = false, name = "residencyStandard2DMultisampleBlockShape", stars = 0, type = "VkBool32" }, { const = false, name = "residencyStandard3DBlockShape", stars = 0, type = "VkBool32" }, { const = false, name = "residencyAlignedMipSize", stars = 0, type = "VkBool32" }, { const = false, name = "residencyNonResidentStrict", stars = 0, type = "VkBool32" } } },
		VkPipelineColorBlendAttachmentState = {
			members = { { const = false, name = "blendEnable", stars = 0, type = "VkBool32" }, { const = false, name = "srcColorBlendFactor", stars = 0, type = "VkBlendFactor" }, { const = false, name = "dstColorBlendFactor", stars = 0, type = "VkBlendFactor" }, { const = false, name = "colorBlendOp", stars = 0, type = "VkBlendOp" }, { const = false, name = "srcAlphaBlendFactor", stars = 0, type = "VkBlendFactor" }, { const = false, name = "dstAlphaBlendFactor", stars = 0, type = "VkBlendFactor" }, { const = false, name = "alphaBlendOp", stars = 0, type = "VkBlendOp" }, { const = false, name = "colorWriteMask", optional = "true", stars = 0, type = "VkColorComponentFlags" } } },
		VkPipelineColorBlendStateCreateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_PIPELINE_COLOR_BLEND_STATE_CREATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "flags", optional = "true", stars = 0, type = "VkPipelineColorBlendStateCreateFlags" }, { const = false, name = "logicOpEnable", stars = 0, type = "VkBool32" }, { const = false, free = true, name = "logicOp", stars = 0, type = "VkLogicOp" }, { const = false, name = "attachmentCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, len = "attachmentCount", name = "pAttachments", optional = "true", stars = 1, type = "VkPipelineColorBlendAttachmentState" }, { const = false, count = "4", name = "blendConstants", stars = 0, type = "float" } } },
		VkPipelineDepthStencilStateCreateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_PIPELINE_DEPTH_STENCIL_STATE_CREATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "flags", optional = "true", stars = 0, type = "VkPipelineDepthStencilStateCreateFlags" }, { const = false, name = "depthTestEnable", stars = 0, type = "VkBool32" }, { const = false, name = "depthWriteEnable", stars = 0, type = "VkBool32" }, { const = false, name = "depthCompareOp", stars = 0, type = "VkCompareOp" }, { const = false, name = "depthBoundsTestEnable", stars = 0, type = "VkBool32" }, { const = false, name = "stencilTestEnable", stars = 0, type = "VkBool32" }, { const = false, name = "front", stars = 0, type = "VkStencilOpState" }, { const = false, name = "back", stars = 0, type = "VkStencilOpState" }, { const = false, name = "minDepthBounds", stars = 0, type = "float" }, { const = false, name = "maxDepthBounds", stars = 0, type = "float" } } },
		VkPipelineDynamicStateCreateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_PIPELINE_DYNAMIC_STATE_CREATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "flags", optional = "true", stars = 0, type = "VkPipelineDynamicStateCreateFlags" }, { const = false, name = "dynamicStateCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, len = "dynamicStateCount", name = "pDynamicStates", stars = 1, type = "VkDynamicState" } } },
		VkPipelineInputAssemblyStateCreateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_PIPELINE_INPUT_ASSEMBLY_STATE_CREATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "flags", optional = "true", stars = 0, type = "VkPipelineInputAssemblyStateCreateFlags" }, { const = false, name = "topology", stars = 0, type = "VkPrimitiveTopology" }, { const = false, name = "primitiveRestartEnable", stars = 0, type = "VkBool32" } } },
		VkPipelineLayoutCreateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_PIPELINE_LAYOUT_CREATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "flags", optional = "true", stars = 0, type = "VkPipelineLayoutCreateFlags" }, { const = false, name = "setLayoutCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, len = "setLayoutCount", name = "pSetLayouts", optional = "false,true", stars = 1, type = "VkDescriptorSetLayout" }, { const = false, name = "pushConstantRangeCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, len = "pushConstantRangeCount", name = "pPushConstantRanges", stars = 1, type = "VkPushConstantRange" } } },
		VkPipelineMultisampleStateCreateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_PIPELINE_MULTISAMPLE_STATE_CREATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "flags", optional = "true", stars = 0, type = "VkPipelineMultisampleStateCreateFlags" }, { const = false, name = "rasterizationSamples", stars = 0, type = "VkSampleCountFlagBits" }, { const = false, name = "sampleShadingEnable", stars = 0, type = "VkBool32" }, { const = false, name = "minSampleShading", stars = 0, type = "float" }, { const = true, free = true, len = "(rasterizationSamples + 31) / 32", name = "pSampleMask", optional = "true", stars = 1, type = "VkSampleMask" }, { const = false, name = "alphaToCoverageEnable", stars = 0, type = "VkBool32" }, { const = false, name = "alphaToOneEnable", stars = 0, type = "VkBool32" } } },
		VkPipelineRasterizationStateCreateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_PIPELINE_RASTERIZATION_STATE_CREATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "flags", optional = "true", stars = 0, type = "VkPipelineRasterizationStateCreateFlags" }, { const = false, name = "depthClampEnable", stars = 0, type = "VkBool32" }, { const = false, name = "rasterizerDiscardEnable", stars = 0, type = "VkBool32" }, { const = false, name = "polygonMode", stars = 0, type = "VkPolygonMode" }, { const = false, name = "cullMode", optional = "true", stars = 0, type = "VkCullModeFlags" }, { const = false, name = "frontFace", stars = 0, type = "VkFrontFace" }, { const = false, name = "depthBiasEnable", stars = 0, type = "VkBool32" }, { const = false, name = "depthBiasConstantFactor", stars = 0, type = "float" }, { const = false, name = "depthBiasClamp", stars = 0, type = "float" }, { const = false, name = "depthBiasSlopeFactor", stars = 0, type = "float" }, { const = false, name = "lineWidth", stars = 0, type = "float" } } },
		VkPipelineShaderStageCreateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "flags", optional = "true", stars = 0, type = "VkPipelineShaderStageCreateFlags" }, { const = false, name = "stage", stars = 0, type = "VkShaderStageFlagBits" }, { const = false, name = "module", optional = "true", stars = 0, type = "VkShaderModule" }, { const = true, len = "null-terminated", name = "pName", stars = 1, type = "char" }, { const = true, name = "pSpecializationInfo", optional = "true", stars = 1, type = "VkSpecializationInfo" } } },
		VkPipelineVertexInputStateCreateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_PIPELINE_VERTEX_INPUT_STATE_CREATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "flags", optional = "true", stars = 0, type = "VkPipelineVertexInputStateCreateFlags" }, { const = false, name = "vertexBindingDescriptionCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, len = "vertexBindingDescriptionCount", name = "pVertexBindingDescriptions", stars = 1, type = "VkVertexInputBindingDescription" }, { const = false, name = "vertexAttributeDescriptionCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, len = "vertexAttributeDescriptionCount", name = "pVertexAttributeDescriptions", stars = 1, type = "VkVertexInputAttributeDescription" } } },
		VkPipelineViewportStateCreateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_PIPELINE_VIEWPORT_STATE_CREATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "flags", optional = "true", stars = 0, type = "VkPipelineViewportStateCreateFlags" }, { const = false, name = "viewportCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, free = true, len = "viewportCount", name = "pViewports", optional = "true", stars = 1, type = "VkViewport" }, { const = false, name = "scissorCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, free = true, len = "scissorCount", name = "pScissors", optional = "true", stars = 1, type = "VkRect2D" } } },
		VkPushConstantRange = {
			members = { { const = false, name = "stageFlags", stars = 0, type = "VkShaderStageFlags" }, { const = false, name = "offset", stars = 0, type = "uint32_t" }, { const = false, name = "size", stars = 0, type = "uint32_t" } } },
		VkQueueFamilyProperties = {
			given_back = true,
			members = { { const = false, name = "queueFlags", optional = "true", stars = 0, type = "VkQueueFlags" }, { const = false, name = "queueCount", stars = 0, type = "uint32_t" }, { const = false, name = "timestampValidBits", stars = 0, type = "uint32_t" }, { const = false, name = "minImageTransferGranularity", stars = 0, type = "VkExtent3D" } } },
		VkRect2D = {
			members = { { const = false, name = "offset", stars = 0, type = "VkOffset2D" }, { const = false, name = "extent", stars = 0, type = "VkExtent2D" } } },
		VkRenderPassBeginInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_RENDER_PASS_BEGIN_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "renderPass", stars = 0, type = "VkRenderPass" }, { const = false, name = "framebuffer", stars = 0, type = "VkFramebuffer" }, { const = false, name = "renderArea", stars = 0, type = "VkRect2D" }, { const = false, name = "clearValueCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, free = true, len = "clearValueCount", name = "pClearValues", stars = 1, type = "VkClearValue" } } },
		VkRenderPassCreateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_RENDER_PASS_CREATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "flags", optional = "true", stars = 0, type = "VkRenderPassCreateFlags" }, { const = false, name = "attachmentCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, len = "attachmentCount", name = "pAttachments", stars = 1, type = "VkAttachmentDescription" }, { const = false, name = "subpassCount", stars = 0, type = "uint32_t" }, { const = true, len = "subpassCount", name = "pSubpasses", stars = 1, type = "VkSubpassDescription" }, { const = false, name = "dependencyCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, len = "dependencyCount", name = "pDependencies", stars = 1, type = "VkSubpassDependency" } } },
		VkSemaphoreCreateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_SEMAPHORE_CREATE_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "flags", optional = "true", stars = 0, type = "VkSemaphoreCreateFlags" } } },
		VkSemaphoreGetFdInfoKHR = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_SEMAPHORE_GET_FD_INFO_KHR" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "semaphore", stars = 0, type = "VkSemaphore" }, { const = false, name = "handleType", stars = 0, type = "VkExternalSemaphoreHandleTypeFlagBits" } } },
		VkShaderModuleCreateInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_SHADER_MODULE_CREATE_INFO" }, { const = true, free = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "flags", optional = "true", stars = 0, type = "VkShaderModuleCreateFlags" }, { const = false, name = "codeSize", stars = 0, type = "size_t" }, { const = true, len = "codeSize / 4", name = "pCode", stars = 1, type = "uint32_t" } } },
		VkStencilOpState = {
			members = { { const = false, name = "failOp", stars = 0, type = "VkStencilOp" }, { const = false, name = "passOp", stars = 0, type = "VkStencilOp" }, { const = false, name = "depthFailOp", stars = 0, type = "VkStencilOp" }, { const = false, name = "compareOp", stars = 0, type = "VkCompareOp" }, { const = false, name = "compareMask", stars = 0, type = "uint32_t" }, { const = false, name = "writeMask", stars = 0, type = "uint32_t" }, { const = false, name = "reference", stars = 0, type = "uint32_t" } } },
		VkSubmitInfo = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_SUBMIT_INFO" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, name = "waitSemaphoreCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, len = "waitSemaphoreCount", name = "pWaitSemaphores", stars = 1, type = "VkSemaphore" }, { const = true, len = "waitSemaphoreCount", name = "pWaitDstStageMask", optional = "false,true", stars = 1, type = "VkPipelineStageFlags" }, { const = false, name = "commandBufferCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, len = "commandBufferCount", name = "pCommandBuffers", stars = 1, type = "VkCommandBuffer" }, { const = false, name = "signalSemaphoreCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, len = "signalSemaphoreCount", name = "pSignalSemaphores", stars = 1, type = "VkSemaphore" } } },
		VkSubpassDescription = {
			members = { { const = false, name = "flags", optional = "true", stars = 0, type = "VkSubpassDescriptionFlags" }, { const = false, name = "pipelineBindPoint", stars = 0, type = "VkPipelineBindPoint" }, { const = false, name = "inputAttachmentCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, len = "inputAttachmentCount", name = "pInputAttachments", stars = 1, type = "VkAttachmentReference" }, { const = false, name = "colorAttachmentCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, len = "colorAttachmentCount", name = "pColorAttachments", stars = 1, type = "VkAttachmentReference" }, { const = true, len = "colorAttachmentCount", name = "pResolveAttachments", optional = "true", stars = 1, type = "VkAttachmentReference" }, { const = true, name = "pDepthStencilAttachment", optional = "true", stars = 1, type = "VkAttachmentReference" }, { const = false, name = "preserveAttachmentCount", optional = "true", stars = 0, type = "uint32_t" }, { const = true, len = "preserveAttachmentCount", name = "pPreserveAttachments", stars = 1, type = "uint32_t" } } },
		VkSubresourceLayout = {
			members = { { const = false, name = "offset", stars = 0, type = "VkDeviceSize" }, { const = false, name = "size", stars = 0, type = "VkDeviceSize" }, { const = false, name = "rowPitch", stars = 0, type = "VkDeviceSize" }, { const = false, name = "arrayPitch", stars = 0, type = "VkDeviceSize" }, { const = false, name = "depthPitch", stars = 0, type = "VkDeviceSize" } } },
		VkViewport = {
			members = { { const = false, free = true, name = "x", stars = 0, type = "float" }, { const = false, free = true, name = "y", stars = 0, type = "float" }, { const = false, free = true, name = "width", stars = 0, type = "float" }, { const = false, free = true, name = "height", stars = 0, type = "float" }, { const = false, name = "minDepth", stars = 0, type = "float" }, { const = false, name = "maxDepth", stars = 0, type = "float" } } },
		VkWriteDescriptorSet = {
			members = { { const = false, name = "sType", stars = 0, type = "VkStructureType", value = "VK_STRUCTURE_TYPE_WRITE_DESCRIPTOR_SET" }, { const = true, name = "pNext", optional = "true", stars = 1, type = "void" }, { const = false, free = true, name = "dstSet", stars = 0, type = "VkDescriptorSet" }, { const = false, name = "dstBinding", stars = 0, type = "uint32_t" }, { const = false, name = "dstArrayElement", stars = 0, type = "uint32_t" }, { const = false, name = "descriptorCount", stars = 0, type = "uint32_t" }, { const = false, name = "descriptorType", stars = 0, type = "VkDescriptorType" }, { const = true, free = true, len = "descriptorCount", name = "pImageInfo", stars = 1, type = "VkDescriptorImageInfo" }, { const = true, free = true, len = "descriptorCount", name = "pBufferInfo", stars = 1, type = "VkDescriptorBufferInfo" }, { const = true, free = true, len = "descriptorCount", name = "pTexelBufferView", stars = 1, type = "VkBufferView" } } } },
	version = "1.4.363" }
