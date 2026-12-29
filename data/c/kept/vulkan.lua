-- Made by lua/gpu/from_khronos/write.lua from Khronos' description of Vulkan 1.4.363 and lua/gpu/from_khronos/chosen.lua: a
-- Description, as lua/bind/core.lua takes it, and the constants.
return { description = {
declarations = {
"void *@get_from_loader(void *instance, const char *name) __asm__(\"vkGetInstanceProcAddr\");",
"void *@get_from_driver(void *instance, const char *name) __asm__(\"vk_icdGetInstanceProcAddr\");",
"int32_t @agree_on_version(uint32_t *version) __asm__(\"vk_icdNegotiateLoaderICDInterfaceVersion\");",
"typedef struct { int32_t sType; const void *pNext; void * commandPool; int32_t level; uint32_t commandBufferCount; } @VkCommandBufferAllocateInfo;",
"typedef struct { int32_t sType; const void *pNext; void * descriptorPool; uint32_t descriptorSetCount; const void *pSetLayouts; } @VkDescriptorSetAllocateInfo;",
"typedef struct { int32_t sType; const void *pNext; uint64_t allocationSize; uint32_t memoryTypeIndex; } @VkMemoryAllocateInfo;",
"typedef struct { int32_t sType; const void *pNext; void * image; void * buffer; } @VkMemoryDedicatedAllocateInfo;",
"typedef struct { int32_t sType; const void *pNext; uint32_t handleTypes; } @VkExportMemoryAllocateInfo;",
"typedef struct { int32_t sType; const void *pNext; uint32_t flags; const void *pInheritanceInfo; } @VkCommandBufferBeginInfo;",
"typedef struct { int32_t x; int32_t y; } @VkOffset2D;",
"typedef struct { uint32_t width; uint32_t height; } @VkExtent2D;",
"typedef struct { @VkOffset2D offset; @VkExtent2D extent; } @VkRect2D;",
"typedef struct { int32_t sType; const void *pNext; void * renderPass; void * framebuffer; @VkRect2D renderArea; uint32_t clearValueCount; const void *pClearValues; } @VkRenderPassBeginInfo;",
"typedef struct { uint32_t aspectMask; uint32_t mipLevel; uint32_t baseArrayLayer; uint32_t layerCount; } @VkImageSubresourceLayers;",
"typedef struct { int32_t x; int32_t y; int32_t z; } @VkOffset3D;",
"typedef struct { uint32_t width; uint32_t height; uint32_t depth; } @VkExtent3D;",
"typedef struct { uint64_t bufferOffset; uint32_t bufferRowLength; uint32_t bufferImageHeight; @VkImageSubresourceLayers imageSubresource; @VkOffset3D imageOffset; @VkExtent3D imageExtent; } @VkBufferImageCopy;",
"typedef struct { @VkImageSubresourceLayers srcSubresource; @VkOffset3D srcOffset; @VkImageSubresourceLayers dstSubresource; @VkOffset3D dstOffset; @VkExtent3D extent; } @VkImageCopy;",
"typedef struct { int32_t sType; const void *pNext; uint32_t srcAccessMask; uint32_t dstAccessMask; uint32_t srcQueueFamilyIndex; uint32_t dstQueueFamilyIndex; void * buffer; uint64_t offset; uint64_t size; } @VkBufferMemoryBarrier;",
"typedef struct { uint32_t aspectMask; uint32_t baseMipLevel; uint32_t levelCount; uint32_t baseArrayLayer; uint32_t layerCount; } @VkImageSubresourceRange;",
"typedef struct { int32_t sType; const void *pNext; uint32_t srcAccessMask; uint32_t dstAccessMask; int32_t oldLayout; int32_t newLayout; uint32_t srcQueueFamilyIndex; uint32_t dstQueueFamilyIndex; void * image; @VkImageSubresourceRange subresourceRange; } @VkImageMemoryBarrier;",
"typedef struct { float x; float y; float width; float height; float minDepth; float maxDepth; } @VkViewport;",
"typedef struct { int32_t sType; const void *pNext; uint32_t flags; uint64_t size; uint32_t usage; int32_t sharingMode; uint32_t queueFamilyIndexCount; const void *pQueueFamilyIndices; } @VkBufferCreateInfo;",
"typedef struct { int32_t sType; const void *pNext; uint32_t flags; uint32_t queueFamilyIndex; } @VkCommandPoolCreateInfo;",
"typedef struct { int32_t sType; const void *pNext; uint32_t flags; uint32_t maxSets; uint32_t poolSizeCount; const void *pPoolSizes; } @VkDescriptorPoolCreateInfo;",
"typedef struct { int32_t type; uint32_t descriptorCount; } @VkDescriptorPoolSize;",
"typedef struct { int32_t sType; const void *pNext; uint32_t flags; uint32_t bindingCount; const void *pBindings; } @VkDescriptorSetLayoutCreateInfo;",
"typedef struct { uint32_t binding; int32_t descriptorType; uint32_t descriptorCount; uint32_t stageFlags; const void *pImmutableSamplers; } @VkDescriptorSetLayoutBinding;",
"typedef struct { int32_t sType; const void *pNext; uint32_t flags; uint32_t queueCreateInfoCount; const void *pQueueCreateInfos; uint32_t enabledLayerCount; const void *ppEnabledLayerNames; uint32_t enabledExtensionCount; const void *ppEnabledExtensionNames; const void *pEnabledFeatures; } @VkDeviceCreateInfo;",
"typedef struct { int32_t sType; const void *pNext; uint32_t flags; uint32_t queueFamilyIndex; uint32_t queueCount; const void *pQueuePriorities; } @VkDeviceQueueCreateInfo;",
"typedef struct { uint32_t robustBufferAccess; uint32_t fullDrawIndexUint32; uint32_t imageCubeArray; uint32_t independentBlend; uint32_t geometryShader; uint32_t tessellationShader; uint32_t sampleRateShading; uint32_t dualSrcBlend; uint32_t logicOp; uint32_t multiDrawIndirect; uint32_t drawIndirectFirstInstance; uint32_t depthClamp; uint32_t depthBiasClamp; uint32_t fillModeNonSolid; uint32_t depthBounds; uint32_t wideLines; uint32_t largePoints; uint32_t alphaToOne; uint32_t multiViewport; uint32_t samplerAnisotropy; uint32_t textureCompressionETC2; uint32_t textureCompressionASTC_LDR; uint32_t textureCompressionBC; uint32_t occlusionQueryPrecise; uint32_t pipelineStatisticsQuery; uint32_t vertexPipelineStoresAndAtomics; uint32_t fragmentStoresAndAtomics; uint32_t shaderTessellationAndGeometryPointSize; uint32_t shaderImageGatherExtended; uint32_t shaderStorageImageExtendedFormats; uint32_t shaderStorageImageMultisample; uint32_t shaderStorageImageReadWithoutFormat; uint32_t shaderStorageImageWriteWithoutFormat; uint32_t shaderUniformBufferArrayDynamicIndexing; uint32_t shaderSampledImageArrayDynamicIndexing; uint32_t shaderStorageBufferArrayDynamicIndexing; uint32_t shaderStorageImageArrayDynamicIndexing; uint32_t shaderClipDistance; uint32_t shaderCullDistance; uint32_t shaderFloat64; uint32_t shaderInt64; uint32_t shaderInt16; uint32_t shaderResourceResidency; uint32_t shaderResourceMinLod; uint32_t sparseBinding; uint32_t sparseResidencyBuffer; uint32_t sparseResidencyImage2D; uint32_t sparseResidencyImage3D; uint32_t sparseResidency2Samples; uint32_t sparseResidency4Samples; uint32_t sparseResidency8Samples; uint32_t sparseResidency16Samples; uint32_t sparseResidencyAliased; uint32_t variableMultisampleRate; uint32_t inheritedQueries; } @VkPhysicalDeviceFeatures;",
"typedef struct { int32_t sType; const void *pNext; uint32_t flags; } @VkFenceCreateInfo;",
"typedef struct { int32_t sType; const void *pNext; uint32_t flags; void * renderPass; uint32_t attachmentCount; const void *pAttachments; uint32_t width; uint32_t height; uint32_t layers; } @VkFramebufferCreateInfo;",
"typedef struct { int32_t sType; const void *pNext; uint32_t flags; uint32_t stageCount; const void *pStages; const void *pVertexInputState; const void *pInputAssemblyState; const void *pTessellationState; const void *pViewportState; const void *pRasterizationState; const void *pMultisampleState; const void *pDepthStencilState; const void *pColorBlendState; const void *pDynamicState; void * layout; void * renderPass; uint32_t subpass; void * basePipelineHandle; int32_t basePipelineIndex; } @VkGraphicsPipelineCreateInfo;",
"typedef struct { int32_t sType; const void *pNext; uint32_t flags; int32_t stage; void * module; const void *pName; const void *pSpecializationInfo; } @VkPipelineShaderStageCreateInfo;",
"typedef struct { int32_t sType; const void *pNext; uint32_t flags; uint32_t vertexBindingDescriptionCount; const void *pVertexBindingDescriptions; uint32_t vertexAttributeDescriptionCount; const void *pVertexAttributeDescriptions; } @VkPipelineVertexInputStateCreateInfo;",
"typedef struct { int32_t sType; const void *pNext; uint32_t flags; int32_t topology; uint32_t primitiveRestartEnable; } @VkPipelineInputAssemblyStateCreateInfo;",
"typedef struct { int32_t sType; const void *pNext; uint32_t flags; uint32_t viewportCount; const void *pViewports; uint32_t scissorCount; const void *pScissors; } @VkPipelineViewportStateCreateInfo;",
"typedef struct { int32_t sType; const void *pNext; uint32_t flags; uint32_t depthClampEnable; uint32_t rasterizerDiscardEnable; int32_t polygonMode; uint32_t cullMode; int32_t frontFace; uint32_t depthBiasEnable; float depthBiasConstantFactor; float depthBiasClamp; float depthBiasSlopeFactor; float lineWidth; } @VkPipelineRasterizationStateCreateInfo;",
"typedef struct { int32_t sType; const void *pNext; uint32_t flags; int32_t rasterizationSamples; uint32_t sampleShadingEnable; float minSampleShading; const void *pSampleMask; uint32_t alphaToCoverageEnable; uint32_t alphaToOneEnable; } @VkPipelineMultisampleStateCreateInfo;",
"typedef struct { int32_t failOp; int32_t passOp; int32_t depthFailOp; int32_t compareOp; uint32_t compareMask; uint32_t writeMask; uint32_t reference; } @VkStencilOpState;",
"typedef struct { int32_t sType; const void *pNext; uint32_t flags; uint32_t depthTestEnable; uint32_t depthWriteEnable; int32_t depthCompareOp; uint32_t depthBoundsTestEnable; uint32_t stencilTestEnable; @VkStencilOpState front; @VkStencilOpState back; float minDepthBounds; float maxDepthBounds; } @VkPipelineDepthStencilStateCreateInfo;",
"typedef struct { int32_t sType; const void *pNext; uint32_t flags; uint32_t logicOpEnable; int32_t logicOp; uint32_t attachmentCount; const void *pAttachments; float blendConstants[4]; } @VkPipelineColorBlendStateCreateInfo;",
"typedef struct { uint32_t blendEnable; int32_t srcColorBlendFactor; int32_t dstColorBlendFactor; int32_t colorBlendOp; int32_t srcAlphaBlendFactor; int32_t dstAlphaBlendFactor; int32_t alphaBlendOp; uint32_t colorWriteMask; } @VkPipelineColorBlendAttachmentState;",
"typedef struct { int32_t sType; const void *pNext; uint32_t flags; uint32_t dynamicStateCount; const void *pDynamicStates; } @VkPipelineDynamicStateCreateInfo;",
"typedef struct { int32_t sType; const void *pNext; uint32_t flags; int32_t imageType; int32_t format; @VkExtent3D extent; uint32_t mipLevels; uint32_t arrayLayers; int32_t samples; int32_t tiling; uint32_t usage; int32_t sharingMode; uint32_t queueFamilyIndexCount; const void *pQueueFamilyIndices; int32_t initialLayout; } @VkImageCreateInfo;",
"typedef struct { int32_t sType; const void *pNext; uint32_t handleTypes; } @VkExternalMemoryImageCreateInfo;",
"typedef struct { int32_t sType; const void *pNext; uint32_t drmFormatModifierCount; const void *pDrmFormatModifiers; } @VkImageDrmFormatModifierListCreateInfoEXT;",
"typedef struct { int32_t r; int32_t g; int32_t b; int32_t a; } @VkComponentMapping;",
"typedef struct { int32_t sType; const void *pNext; uint32_t flags; void * image; int32_t viewType; int32_t format; @VkComponentMapping components; @VkImageSubresourceRange subresourceRange; } @VkImageViewCreateInfo;",
"typedef struct { int32_t sType; const void *pNext; uint32_t flags; const void *pApplicationInfo; uint32_t enabledLayerCount; const void *ppEnabledLayerNames; uint32_t enabledExtensionCount; const void *ppEnabledExtensionNames; } @VkInstanceCreateInfo;",
"typedef struct { int32_t sType; const void *pNext; const void *pApplicationName; uint32_t applicationVersion; const void *pEngineName; uint32_t engineVersion; uint32_t apiVersion; } @VkApplicationInfo;",
"typedef struct { int32_t sType; const void *pNext; uint32_t flags; uint32_t setLayoutCount; const void *pSetLayouts; uint32_t pushConstantRangeCount; const void *pPushConstantRanges; } @VkPipelineLayoutCreateInfo;",
"typedef struct { uint32_t stageFlags; uint32_t offset; uint32_t size; } @VkPushConstantRange;",
"typedef struct { int32_t sType; const void *pNext; uint32_t flags; uint32_t attachmentCount; const void *pAttachments; uint32_t subpassCount; const void *pSubpasses; uint32_t dependencyCount; const void *pDependencies; } @VkRenderPassCreateInfo;",
"typedef struct { uint32_t flags; int32_t format; int32_t samples; int32_t loadOp; int32_t storeOp; int32_t stencilLoadOp; int32_t stencilStoreOp; int32_t initialLayout; int32_t finalLayout; } @VkAttachmentDescription;",
"typedef struct { uint32_t flags; int32_t pipelineBindPoint; uint32_t inputAttachmentCount; const void *pInputAttachments; uint32_t colorAttachmentCount; const void *pColorAttachments; const void *pResolveAttachments; const void *pDepthStencilAttachment; uint32_t preserveAttachmentCount; const void *pPreserveAttachments; } @VkSubpassDescription;",
"typedef struct { uint32_t attachment; int32_t layout; } @VkAttachmentReference;",
"typedef struct { int32_t sType; const void *pNext; uint32_t flags; } @VkSemaphoreCreateInfo;",
"typedef struct { int32_t sType; const void *pNext; uint32_t handleTypes; } @VkExportSemaphoreCreateInfo;",
"typedef struct { int32_t sType; const void *pNext; uint32_t flags; uint64_t codeSize; const void *pCode; } @VkShaderModuleCreateInfo;",
"typedef struct { char extensionName[256]; uint32_t specVersion; } @VkExtensionProperties;",
"typedef struct { uint64_t size; uint64_t alignment; uint32_t memoryTypeBits; } @VkMemoryRequirements;",
"typedef struct { int32_t sType; const void *pNext; uint64_t drmFormatModifier; } @VkImageDrmFormatModifierPropertiesEXT;",
"typedef struct { uint32_t aspectMask; uint32_t mipLevel; uint32_t arrayLayer; } @VkImageSubresource;",
"typedef struct { uint64_t offset; uint64_t size; uint64_t rowPitch; uint64_t arrayPitch; uint64_t depthPitch; } @VkSubresourceLayout;",
"typedef struct { int32_t sType; const void *pNext; void * memory; int32_t handleType; } @VkMemoryGetFdInfoKHR;",
"typedef struct { int32_t sType; const void *pNext; int32_t handleType; } @VkPhysicalDeviceExternalSemaphoreInfo;",
"typedef struct { int32_t sType; const void *pNext; uint32_t exportFromImportedHandleTypes; uint32_t compatibleHandleTypes; uint32_t externalSemaphoreFeatures; } @VkExternalSemaphoreProperties;",
"typedef struct { uint32_t linearTilingFeatures; uint32_t optimalTilingFeatures; uint32_t bufferFeatures; } @VkFormatProperties;",
"typedef struct { int32_t sType; const void *pNext; @VkFormatProperties formatProperties; } @VkFormatProperties2;",
"typedef struct { int32_t sType; const void *pNext; uint32_t drmFormatModifierCount; const void *pDrmFormatModifierProperties; } @VkDrmFormatModifierPropertiesListEXT;",
"typedef struct { uint64_t drmFormatModifier; uint32_t drmFormatModifierPlaneCount; uint32_t drmFormatModifierTilingFeatures; } @VkDrmFormatModifierPropertiesEXT;",
"typedef struct { @VkExtent3D maxExtent; uint32_t maxMipLevels; uint32_t maxArrayLayers; uint32_t sampleCounts; uint64_t maxResourceSize; } @VkImageFormatProperties;",
"typedef struct { int32_t sType; const void *pNext; int32_t format; int32_t type; int32_t tiling; uint32_t usage; uint32_t flags; } @VkPhysicalDeviceImageFormatInfo2;",
"typedef struct { int32_t sType; const void *pNext; int32_t handleType; } @VkPhysicalDeviceExternalImageFormatInfo;",
"typedef struct { int32_t sType; const void *pNext; uint64_t drmFormatModifier; int32_t sharingMode; uint32_t queueFamilyIndexCount; const void *pQueueFamilyIndices; } @VkPhysicalDeviceImageDrmFormatModifierInfoEXT;",
"typedef struct { int32_t sType; const void *pNext; @VkImageFormatProperties imageFormatProperties; } @VkImageFormatProperties2;",
"typedef struct { uint32_t externalMemoryFeatures; uint32_t exportFromImportedHandleTypes; uint32_t compatibleHandleTypes; } @VkExternalMemoryProperties;",
"typedef struct { int32_t sType; const void *pNext; @VkExternalMemoryProperties externalMemoryProperties; } @VkExternalImageFormatProperties;",
"typedef struct { uint32_t propertyFlags; uint32_t heapIndex; } @VkMemoryType;",
"typedef struct { uint64_t size; uint32_t flags; } @VkMemoryHeap;",
"typedef struct { uint32_t memoryTypeCount; @VkMemoryType memoryTypes[32]; uint32_t memoryHeapCount; @VkMemoryHeap memoryHeaps[16]; } @VkPhysicalDeviceMemoryProperties;",
"typedef struct { uint32_t maxImageDimension1D; uint32_t maxImageDimension2D; uint32_t maxImageDimension3D; uint32_t maxImageDimensionCube; uint32_t maxImageArrayLayers; uint32_t maxTexelBufferElements; uint32_t maxUniformBufferRange; uint32_t maxStorageBufferRange; uint32_t maxPushConstantsSize; uint32_t maxMemoryAllocationCount; uint32_t maxSamplerAllocationCount; uint64_t bufferImageGranularity; uint64_t sparseAddressSpaceSize; uint32_t maxBoundDescriptorSets; uint32_t maxPerStageDescriptorSamplers; uint32_t maxPerStageDescriptorUniformBuffers; uint32_t maxPerStageDescriptorStorageBuffers; uint32_t maxPerStageDescriptorSampledImages; uint32_t maxPerStageDescriptorStorageImages; uint32_t maxPerStageDescriptorInputAttachments; uint32_t maxPerStageResources; uint32_t maxDescriptorSetSamplers; uint32_t maxDescriptorSetUniformBuffers; uint32_t maxDescriptorSetUniformBuffersDynamic; uint32_t maxDescriptorSetStorageBuffers; uint32_t maxDescriptorSetStorageBuffersDynamic; uint32_t maxDescriptorSetSampledImages; uint32_t maxDescriptorSetStorageImages; uint32_t maxDescriptorSetInputAttachments; uint32_t maxVertexInputAttributes; uint32_t maxVertexInputBindings; uint32_t maxVertexInputAttributeOffset; uint32_t maxVertexInputBindingStride; uint32_t maxVertexOutputComponents; uint32_t maxTessellationGenerationLevel; uint32_t maxTessellationPatchSize; uint32_t maxTessellationControlPerVertexInputComponents; uint32_t maxTessellationControlPerVertexOutputComponents; uint32_t maxTessellationControlPerPatchOutputComponents; uint32_t maxTessellationControlTotalOutputComponents; uint32_t maxTessellationEvaluationInputComponents; uint32_t maxTessellationEvaluationOutputComponents; uint32_t maxGeometryShaderInvocations; uint32_t maxGeometryInputComponents; uint32_t maxGeometryOutputComponents; uint32_t maxGeometryOutputVertices; uint32_t maxGeometryTotalOutputComponents; uint32_t maxFragmentInputComponents; uint32_t maxFragmentOutputAttachments; uint32_t maxFragmentDualSrcAttachments; uint32_t maxFragmentCombinedOutputResources; uint32_t maxComputeSharedMemorySize; uint32_t maxComputeWorkGroupCount[3]; uint32_t maxComputeWorkGroupInvocations; uint32_t maxComputeWorkGroupSize[3]; uint32_t subPixelPrecisionBits; uint32_t subTexelPrecisionBits; uint32_t mipmapPrecisionBits; uint32_t maxDrawIndexedIndexValue; uint32_t maxDrawIndirectCount; float maxSamplerLodBias; float maxSamplerAnisotropy; uint32_t maxViewports; uint32_t maxViewportDimensions[2]; float viewportBoundsRange[2]; uint32_t viewportSubPixelBits; uint64_t minMemoryMapAlignment; uint64_t minTexelBufferOffsetAlignment; uint64_t minUniformBufferOffsetAlignment; uint64_t minStorageBufferOffsetAlignment; int32_t minTexelOffset; uint32_t maxTexelOffset; int32_t minTexelGatherOffset; uint32_t maxTexelGatherOffset; float minInterpolationOffset; float maxInterpolationOffset; uint32_t subPixelInterpolationOffsetBits; uint32_t maxFramebufferWidth; uint32_t maxFramebufferHeight; uint32_t maxFramebufferLayers; uint32_t framebufferColorSampleCounts; uint32_t framebufferDepthSampleCounts; uint32_t framebufferStencilSampleCounts; uint32_t framebufferNoAttachmentsSampleCounts; uint32_t maxColorAttachments; uint32_t sampledImageColorSampleCounts; uint32_t sampledImageIntegerSampleCounts; uint32_t sampledImageDepthSampleCounts; uint32_t sampledImageStencilSampleCounts; uint32_t storageImageSampleCounts; uint32_t maxSampleMaskWords; uint32_t timestampComputeAndGraphics; float timestampPeriod; uint32_t maxClipDistances; uint32_t maxCullDistances; uint32_t maxCombinedClipAndCullDistances; uint32_t discreteQueuePriorities; float pointSizeRange[2]; float lineWidthRange[2]; float pointSizeGranularity; float lineWidthGranularity; uint32_t strictLines; uint32_t standardSampleLocations; uint64_t optimalBufferCopyOffsetAlignment; uint64_t optimalBufferCopyRowPitchAlignment; uint64_t nonCoherentAtomSize; } @VkPhysicalDeviceLimits;",
"typedef struct { uint32_t residencyStandard2DBlockShape; uint32_t residencyStandard2DMultisampleBlockShape; uint32_t residencyStandard3DBlockShape; uint32_t residencyAlignedMipSize; uint32_t residencyNonResidentStrict; } @VkPhysicalDeviceSparseProperties;",
"typedef struct { uint32_t apiVersion; uint32_t driverVersion; uint32_t vendorID; uint32_t deviceID; int32_t deviceType; char deviceName[256]; uint8_t pipelineCacheUUID[16]; @VkPhysicalDeviceLimits limits; @VkPhysicalDeviceSparseProperties sparseProperties; } @VkPhysicalDeviceProperties;",
"typedef struct { int32_t sType; const void *pNext; @VkPhysicalDeviceProperties properties; } @VkPhysicalDeviceProperties2;",
"typedef struct { int32_t sType; const void *pNext; uint32_t hasPrimary; uint32_t hasRender; int64_t primaryMajor; int64_t primaryMinor; int64_t renderMajor; int64_t renderMinor; } @VkPhysicalDeviceDrmPropertiesEXT;",
"typedef struct { uint32_t queueFlags; uint32_t queueCount; uint32_t timestampValidBits; @VkExtent3D minImageTransferGranularity; } @VkQueueFamilyProperties;",
"typedef struct { int32_t sType; const void *pNext; void * semaphore; int32_t handleType; } @VkSemaphoreGetFdInfoKHR;",
"typedef struct { int32_t sType; const void *pNext; uint32_t waitSemaphoreCount; const void *pWaitSemaphores; const void *pWaitDstStageMask; uint32_t commandBufferCount; const void *pCommandBuffers; uint32_t signalSemaphoreCount; const void *pSignalSemaphores; } @VkSubmitInfo;",
"typedef struct { int32_t sType; const void *pNext; void * dstSet; uint32_t dstBinding; uint32_t dstArrayElement; uint32_t descriptorCount; int32_t descriptorType; const void *pImageInfo; const void *pBufferInfo; const void *pTexelBufferView; } @VkWriteDescriptorSet;",
"typedef struct { void * sampler; void * imageView; int32_t imageLayout; } @VkDescriptorImageInfo;",
"typedef struct { void * buffer; uint64_t offset; uint64_t range; } @VkDescriptorBufferInfo;",
}, layouts = {}, releases = {}, empties = {}, ids = {}, starts = {},
kinds = {
VkBuffer = { name = "VkBuffer", is_number = false },
VkCommandBuffer = { name = "VkCommandBuffer", is_number = false },
VkCommandPool = { name = "VkCommandPool", is_number = false },
VkDescriptorPool = { name = "VkDescriptorPool", is_number = false },
VkDescriptorSet = { name = "VkDescriptorSet", is_number = false },
VkDescriptorSetLayout = { name = "VkDescriptorSetLayout", is_number = false },
VkDevice = { name = "VkDevice", is_number = false },
VkDeviceMemory = { name = "VkDeviceMemory", is_number = false },
VkFence = { name = "VkFence", is_number = false },
VkFramebuffer = { name = "VkFramebuffer", is_number = false },
VkImage = { name = "VkImage", is_number = false },
VkImageView = { name = "VkImageView", is_number = false },
VkInstance = { name = "VkInstance", is_number = false },
VkPhysicalDevice = { name = "VkPhysicalDevice", is_number = false },
VkPipeline = { name = "VkPipeline", is_number = false },
VkPipelineLayout = { name = "VkPipelineLayout", is_number = false },
VkQueue = { name = "VkQueue", is_number = false },
VkRenderPass = { name = "VkRenderPass", is_number = false },
VkSampler = { name = "VkSampler", is_number = false },
VkSemaphore = { name = "VkSemaphore", is_number = false },
VkShaderModule = { name = "VkShaderModule", is_number = false },
},
calls = {
vkAllocateCommandBuffers = [==[
local core, library = ...
local kind_VkDevice = library.kinds.VkDevice
local kind_VkCommandPool = library.kinds.VkCommandPool
local function put_VkCommandBufferAllocateInfo(p, v, held)
	if type(v) ~= "table" then core.refuse("VkCommandBufferAllocateInfo", "a record", v) end
	p.sType = 40
	core.handle("VkCommandBufferAllocateInfo.commandPool", kind_VkCommandPool, v.commandPool)
	held[#held + 1] = v.commandPool.cell
	p.commandPool = v.commandPool.cell.pointer
	p.level = 0
	p.commandBufferCount = 1
end
local type_VkCommandBufferAllocateInfo = core.struct(library, "@VkCommandBufferAllocateInfo")
local type_address = core.struct(library, "void *")
local call_vkAllocateCommandBuffers = core.through(library, "vkAllocateCommandBuffers", "int32_t (*)(void *, const void *, const void *)")
local kind_VkCommandBuffer = library.kinds.VkCommandBuffer
local call_vkFreeCommandBuffers = core.through(library, "vkFreeCommandBuffers", "void (*)(void *, void *, uint32_t, const void *)")
return function(device, pAllocateInfo)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkAllocateCommandBuffers.device", kind_VkDevice, device)
	held[#held + 1] = device.cell
	a1 = device.cell.pointer
	local a2
	do
		local one = core.scratch(type_VkCommandBufferAllocateInfo, 1)
		put_VkCommandBufferAllocateInfo(one[0], pAllocateInfo, held)
		a2 = one
	end
	local a3 = core.scratch(type_address, 1)
	local whose = core.card.whose("vkAllocateCommandBuffers", held)
	local code = call_vkAllocateCommandBuffers(a1, a2, a3)
	if code < 0 then return nil, code end
	local pool = pAllocateInfo.commandPool.cell.pointer
	local ending = { symbol = "vkFreeCommandBuffers", call = function(object)
		call_vkFreeCommandBuffers(a1, pool, 1, core.placed(object))
	end }
	local result = core.made(kind_VkCommandBuffer, a3[0], ending, held)
	core.card.belongs(result, whose)
	return result
end
]==],
vkAllocateDescriptorSets = [==[
local core, library = ...
local kind_VkDevice = library.kinds.VkDevice
local kind_VkDescriptorPool = library.kinds.VkDescriptorPool
local type_address = core.struct(library, "void *")
local kind_VkDescriptorSetLayout = library.kinds.VkDescriptorSetLayout
local function put_VkDescriptorSetAllocateInfo(p, v, held)
	if type(v) ~= "table" then core.refuse("VkDescriptorSetAllocateInfo", "a record", v) end
	p.sType = 34
	core.handle("VkDescriptorSetAllocateInfo.descriptorPool", kind_VkDescriptorPool, v.descriptorPool)
	held[#held + 1] = v.descriptorPool.cell
	p.descriptorPool = v.descriptorPool.cell.pointer
	core.some("VkDescriptorSetAllocateInfo.pSetLayouts", v.pSetLayouts, 1, 64)
	do
		local list, count = core.scratch(type_address, #v.pSetLayouts), #v.pSetLayouts
		for i = 1, count do
			core.handle("VkDescriptorSetAllocateInfo.pSetLayouts", kind_VkDescriptorSetLayout, v.pSetLayouts[i])
			held[#held + 1] = v.pSetLayouts[i].cell
			list[i - 1] = v.pSetLayouts[i].cell.pointer
		end
		p.pSetLayouts = list
		p.descriptorSetCount = count
	end
end
local type_VkDescriptorSetAllocateInfo = core.struct(library, "@VkDescriptorSetAllocateInfo")
local call_vkAllocateDescriptorSets = core.through(library, "vkAllocateDescriptorSets", "int32_t (*)(void *, const void *, const void *)")
local kind_VkDescriptorSet = library.kinds.VkDescriptorSet
return function(device, pAllocateInfo)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkAllocateDescriptorSets.device", kind_VkDevice, device)
	held[#held + 1] = device.cell
	a1 = device.cell.pointer
	local a2
	do
		local one = core.scratch(type_VkDescriptorSetAllocateInfo, 1)
		put_VkDescriptorSetAllocateInfo(one[0], pAllocateInfo, held)
		a2 = one
	end
	local a3 = core.scratch(type_address, 1)
	local whose = core.card.whose("vkAllocateDescriptorSets", held)
	local code = call_vkAllocateDescriptorSets(a1, a2, a3)
	if code < 0 then return nil, code end
	return core.card.belongs(core.made(kind_VkDescriptorSet, a3[0], nil, held), whose)
end
]==],
vkAllocateMemory = [==[
local core, library = ...
local kind_VkDevice = library.kinds.VkDevice
local kind_VkImage = library.kinds.VkImage
local function put_VkMemoryDedicatedAllocateInfo(p, v, held)
	if type(v) ~= "table" then core.refuse("VkMemoryDedicatedAllocateInfo", "a record", v) end
	p.sType = 1000127001
	core.handle("VkMemoryDedicatedAllocateInfo.image", kind_VkImage, v.image)
	p.image = v.image.cell.pointer
end
local type_VkMemoryDedicatedAllocateInfo = core.struct(library, "@VkMemoryDedicatedAllocateInfo")
local function put_VkExportMemoryAllocateInfo(p, v, held)
	p.sType = 1000072002
	p.handleTypes = 512
end
local type_VkExportMemoryAllocateInfo = core.struct(library, "@VkExportMemoryAllocateInfo")
local function put_VkMemoryAllocateInfo(p, v, held)
	if type(v) ~= "table" then core.refuse("VkMemoryAllocateInfo", "a record", v) end
	p.sType = 5
	core.whole("VkMemoryAllocateInfo.allocationSize", v.allocationSize, 1, 9007199254740991)
	p.allocationSize = v.allocationSize
	core.whole("VkMemoryAllocateInfo.memoryTypeIndex", v.memoryTypeIndex, 0, 4294967295)
	p.memoryTypeIndex = v.memoryTypeIndex
	if v.VkMemoryDedicatedAllocateInfo ~= nil then
		local one = core.scratch(type_VkMemoryDedicatedAllocateInfo, 1)
		put_VkMemoryDedicatedAllocateInfo(one[0], v.VkMemoryDedicatedAllocateInfo, held)
		one[0].pNext, p.pNext = p.pNext, one
	end
	if v.VkExportMemoryAllocateInfo ~= nil then
		local one = core.scratch(type_VkExportMemoryAllocateInfo, 1)
		put_VkExportMemoryAllocateInfo(one[0], v.VkExportMemoryAllocateInfo, held)
		one[0].pNext, p.pNext = p.pNext, one
	end
end
local type_VkMemoryAllocateInfo = core.struct(library, "@VkMemoryAllocateInfo")
local type_address = core.struct(library, "void *")
local call_vkAllocateMemory = core.through(library, "vkAllocateMemory", "int32_t (*)(void *, const void *, const void *, const void *)")
local kind_VkDeviceMemory = library.kinds.VkDeviceMemory
local call_vkFreeMemory = core.through(library, "vkFreeMemory", "void (*)(void *, void *, const void *)")
return function(device, pAllocateInfo)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkAllocateMemory.device", kind_VkDevice, device)
	held[#held + 1] = device.cell
	a1 = device.cell.pointer
	local a2
	do
		local one = core.scratch(type_VkMemoryAllocateInfo, 1)
		put_VkMemoryAllocateInfo(one[0], pAllocateInfo, held)
		a2 = one
	end
	local a3 = nil
	local a4 = core.scratch(type_address, 1)
	local whose = core.card.whose("vkAllocateMemory", held)
	core.right(core.card.memories < 4096, "vkAllocateMemory", "there are too many already")
	local code = call_vkAllocateMemory(a1, a2, a3, a4)
	if code < 0 then return nil, code end
	local ending = { symbol = "vkFreeMemory", call = function(object)
		call_vkFreeMemory(a1, object, nil)
		core.card.memories = core.card.memories - 1
	end }
	local result = core.made(kind_VkDeviceMemory, a4[0], ending, held)
	core.card.belongs(result, whose)
	core.card.sizes[result.cell] = pAllocateInfo.allocationSize core.card.memories = core.card.memories + 1
	return result
end
]==],
vkBeginCommandBuffer = [==[
local core, library = ...
local kind_VkCommandBuffer = library.kinds.VkCommandBuffer
local function put_VkCommandBufferBeginInfo(p, v, held)
	p.sType = 42
	p.flags = 1
end
local type_VkCommandBufferBeginInfo = core.struct(library, "@VkCommandBufferBeginInfo")
local call_vkBeginCommandBuffer = core.through(library, "vkBeginCommandBuffer", "int32_t (*)(void *, const void *)")
return function(commandBuffer, pBeginInfo)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkBeginCommandBuffer.commandBuffer", kind_VkCommandBuffer, commandBuffer)
	held[#held + 1] = commandBuffer.cell
	a1 = commandBuffer.cell.pointer
	local a2
	do
		local one = core.scratch(type_VkCommandBufferBeginInfo, 1)
		put_VkCommandBufferBeginInfo(one[0], pBeginInfo, held)
		a2 = one
	end
	local whose = core.card.whose("vkBeginCommandBuffer", held)
	local code = call_vkBeginCommandBuffer(a1, a2)
	for i = 1, #held do core.needs(commandBuffer.cell, held[i]) end
	return code
end
]==],
vkBindBufferMemory = [==[
local core, library = ...
local kind_VkDevice = library.kinds.VkDevice
local kind_VkBuffer = library.kinds.VkBuffer
local kind_VkDeviceMemory = library.kinds.VkDeviceMemory
local call_vkBindBufferMemory = core.through(library, "vkBindBufferMemory", "int32_t (*)(void *, void *, void *, uint64_t)")
return function(device, buffer, memory)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkBindBufferMemory.device", kind_VkDevice, device)
	held[#held + 1] = device.cell
	a1 = device.cell.pointer
	local a2
	core.handle("vkBindBufferMemory.buffer", kind_VkBuffer, buffer)
	held[#held + 1] = buffer.cell
	a2 = buffer.cell.pointer
	local a3
	core.handle("vkBindBufferMemory.memory", kind_VkDeviceMemory, memory)
	held[#held + 1] = memory.cell
	a3 = memory.cell.pointer
	local a4 = 0
	local whose = core.card.whose("vkBindBufferMemory", held)
	local code = call_vkBindBufferMemory(a1, a2, a3, a4)
	for i = 1, #held do core.needs(buffer.cell, held[i]) end
	return code
end
]==],
vkBindImageMemory = [==[
local core, library = ...
local kind_VkDevice = library.kinds.VkDevice
local kind_VkImage = library.kinds.VkImage
local kind_VkDeviceMemory = library.kinds.VkDeviceMemory
local call_vkBindImageMemory = core.through(library, "vkBindImageMemory", "int32_t (*)(void *, void *, void *, uint64_t)")
return function(device, image, memory)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkBindImageMemory.device", kind_VkDevice, device)
	held[#held + 1] = device.cell
	a1 = device.cell.pointer
	local a2
	core.handle("vkBindImageMemory.image", kind_VkImage, image)
	held[#held + 1] = image.cell
	a2 = image.cell.pointer
	local a3
	core.handle("vkBindImageMemory.memory", kind_VkDeviceMemory, memory)
	held[#held + 1] = memory.cell
	a3 = memory.cell.pointer
	local a4 = 0
	local whose = core.card.whose("vkBindImageMemory", held)
	local code = call_vkBindImageMemory(a1, a2, a3, a4)
	for i = 1, #held do core.needs(image.cell, held[i]) end
	return code
end
]==],
vkCmdBeginRenderPass = [==[
local core, library = ...
local kind_VkCommandBuffer = library.kinds.VkCommandBuffer
local kind_VkRenderPass = library.kinds.VkRenderPass
local kind_VkFramebuffer = library.kinds.VkFramebuffer
local function put_VkOffset2D(p, v, held)
	if type(v) ~= "table" then core.refuse("VkOffset2D", "a record", v) end
	core.whole("VkOffset2D.x", v.x, -2147483648, 2147483647)
	p.x = v.x
	core.whole("VkOffset2D.y", v.y, -2147483648, 2147483647)
	p.y = v.y
end
local function put_VkExtent2D(p, v, held)
	if type(v) ~= "table" then core.refuse("VkExtent2D", "a record", v) end
	core.whole("VkExtent2D.width", v.width, 1, 4294967295)
	p.width = v.width
	core.whole("VkExtent2D.height", v.height, 1, 4294967295)
	p.height = v.height
end
local function put_VkRect2D(p, v, held)
	if type(v) ~= "table" then core.refuse("VkRect2D", "a record", v) end
	put_VkOffset2D(p.offset, v.offset, held)
	put_VkExtent2D(p.extent, v.extent, held)
end
local function put_VkRenderPassBeginInfo(p, v, held)
	if type(v) ~= "table" then core.refuse("VkRenderPassBeginInfo", "a record", v) end
	p.sType = 43
	core.handle("VkRenderPassBeginInfo.renderPass", kind_VkRenderPass, v.renderPass)
	held[#held + 1] = v.renderPass.cell
	p.renderPass = v.renderPass.cell.pointer
	core.handle("VkRenderPassBeginInfo.framebuffer", kind_VkFramebuffer, v.framebuffer)
	held[#held + 1] = v.framebuffer.cell
	p.framebuffer = v.framebuffer.cell.pointer
	put_VkRect2D(p.renderArea, v.renderArea, held)
end
local type_VkRenderPassBeginInfo = core.struct(library, "@VkRenderPassBeginInfo")
local call_vkCmdBeginRenderPass = core.through(library, "vkCmdBeginRenderPass", "void (*)(void *, const void *, int32_t)")
return function(commandBuffer, pRenderPassBegin)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkCmdBeginRenderPass.commandBuffer", kind_VkCommandBuffer, commandBuffer)
	held[#held + 1] = commandBuffer.cell
	a1 = commandBuffer.cell.pointer
	local a2
	do
		local one = core.scratch(type_VkRenderPassBeginInfo, 1)
		put_VkRenderPassBeginInfo(one[0], pRenderPassBegin, held)
		a2 = one
	end
	local a3 = 0
	local whose = core.card.whose("vkCmdBeginRenderPass", held)
	call_vkCmdBeginRenderPass(a1, a2, a3)
	for i = 1, #held do core.needs(commandBuffer.cell, held[i]) end
end
]==],
vkCmdBindDescriptorSets = [==[
local core, library = ...
local kind_VkCommandBuffer = library.kinds.VkCommandBuffer
local kind_VkPipelineLayout = library.kinds.VkPipelineLayout
local type_address = core.struct(library, "void *")
local kind_VkDescriptorSet = library.kinds.VkDescriptorSet
local call_vkCmdBindDescriptorSets = core.through(library, "vkCmdBindDescriptorSets", "void (*)(void *, int32_t, void *, uint32_t, uint32_t, const void *, uint32_t, const void *)")
return function(commandBuffer, layout, firstSet, pDescriptorSets)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkCmdBindDescriptorSets.commandBuffer", kind_VkCommandBuffer, commandBuffer)
	held[#held + 1] = commandBuffer.cell
	a1 = commandBuffer.cell.pointer
	local a2 = 0
	local a3
	core.handle("vkCmdBindDescriptorSets.layout", kind_VkPipelineLayout, layout)
	held[#held + 1] = layout.cell
	a3 = layout.cell.pointer
	local a4
	core.whole("vkCmdBindDescriptorSets.firstSet", firstSet, 0, 4294967295)
	a4 = firstSet
	local a5 = #pDescriptorSets
	local a6
	core.some("vkCmdBindDescriptorSets.pDescriptorSets", pDescriptorSets, 1, 1024)
	do
		local list, count = core.scratch(type_address, #pDescriptorSets), #pDescriptorSets
		for i = 1, count do
			core.handle("vkCmdBindDescriptorSets.pDescriptorSets", kind_VkDescriptorSet, pDescriptorSets[i])
			held[#held + 1] = pDescriptorSets[i].cell
			list[i - 1] = pDescriptorSets[i].cell.pointer
		end
		a6 = list
	end
	local a7 = 0
	local a8 = nil
	local whose = core.card.whose("vkCmdBindDescriptorSets", held)
	call_vkCmdBindDescriptorSets(a1, a2, a3, a4, a5, a6, a7, a8)
	for i = 1, #held do core.needs(commandBuffer.cell, held[i]) end
end
]==],
vkCmdBindIndexBuffer = [==[
local core, library = ...
local kind_VkCommandBuffer = library.kinds.VkCommandBuffer
local kind_VkBuffer = library.kinds.VkBuffer
local values_VkIndexType = { [0] = true, [1] = true }
local call_vkCmdBindIndexBuffer = core.through(library, "vkCmdBindIndexBuffer", "void (*)(void *, void *, uint64_t, int32_t)")
return function(commandBuffer, buffer, offset, indexType)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkCmdBindIndexBuffer.commandBuffer", kind_VkCommandBuffer, commandBuffer)
	held[#held + 1] = commandBuffer.cell
	a1 = commandBuffer.cell.pointer
	local a2
	core.handle("vkCmdBindIndexBuffer.buffer", kind_VkBuffer, buffer)
	held[#held + 1] = buffer.cell
	a2 = buffer.cell.pointer
	local a3
	core.whole("vkCmdBindIndexBuffer.offset", offset, 0, 9007199254740991)
	a3 = offset
	local a4
	core.choice("vkCmdBindIndexBuffer.indexType", indexType, values_VkIndexType)
	a4 = indexType
	local whose = core.card.whose("vkCmdBindIndexBuffer", held)
	call_vkCmdBindIndexBuffer(a1, a2, a3, a4)
	for i = 1, #held do core.needs(commandBuffer.cell, held[i]) end
end
]==],
vkCmdBindPipeline = [==[
local core, library = ...
local kind_VkCommandBuffer = library.kinds.VkCommandBuffer
local kind_VkPipeline = library.kinds.VkPipeline
local call_vkCmdBindPipeline = core.through(library, "vkCmdBindPipeline", "void (*)(void *, int32_t, void *)")
return function(commandBuffer, pipeline)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkCmdBindPipeline.commandBuffer", kind_VkCommandBuffer, commandBuffer)
	held[#held + 1] = commandBuffer.cell
	a1 = commandBuffer.cell.pointer
	local a2 = 0
	local a3
	core.handle("vkCmdBindPipeline.pipeline", kind_VkPipeline, pipeline)
	held[#held + 1] = pipeline.cell
	a3 = pipeline.cell.pointer
	local whose = core.card.whose("vkCmdBindPipeline", held)
	call_vkCmdBindPipeline(a1, a2, a3)
	for i = 1, #held do core.needs(commandBuffer.cell, held[i]) end
end
]==],
vkCmdCopyBufferToImage = [==[
local core, library = ...
local kind_VkCommandBuffer = library.kinds.VkCommandBuffer
local kind_VkBuffer = library.kinds.VkBuffer
local kind_VkImage = library.kinds.VkImage
local type_VkBufferImageCopy = core.struct(library, "@VkBufferImageCopy")
local function put_VkImageSubresourceLayers(p, v, held)
	p.aspectMask = 1
	p.layerCount = 1
end
local function put_VkOffset3D(p, v, held)
	if type(v) ~= "table" then core.refuse("VkOffset3D", "a record", v) end
	core.whole("VkOffset3D.x", v.x, -2147483648, 2147483647)
	p.x = v.x
	core.whole("VkOffset3D.y", v.y, -2147483648, 2147483647)
	p.y = v.y
end
local function put_VkExtent3D(p, v, held)
	if type(v) ~= "table" then core.refuse("VkExtent3D", "a record", v) end
	core.whole("VkExtent3D.width", v.width, 1, 4294967295)
	p.width = v.width
	core.whole("VkExtent3D.height", v.height, 1, 4294967295)
	p.height = v.height
	p.depth = 1
end
local function put_VkBufferImageCopy(p, v, held)
	if type(v) ~= "table" then core.refuse("VkBufferImageCopy", "a record", v) end
	core.whole("VkBufferImageCopy.bufferOffset", v.bufferOffset, 0, 9007199254740991)
	p.bufferOffset = v.bufferOffset
	put_VkImageSubresourceLayers(p.imageSubresource, nil, held)
	put_VkOffset3D(p.imageOffset, v.imageOffset, held)
	put_VkExtent3D(p.imageExtent, v.imageExtent, held)
end
local call_vkCmdCopyBufferToImage = core.through(library, "vkCmdCopyBufferToImage", "void (*)(void *, void *, void *, int32_t, uint32_t, const void *)")
return function(commandBuffer, srcBuffer, dstImage, pRegions)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkCmdCopyBufferToImage.commandBuffer", kind_VkCommandBuffer, commandBuffer)
	held[#held + 1] = commandBuffer.cell
	a1 = commandBuffer.cell.pointer
	local a2
	core.handle("vkCmdCopyBufferToImage.srcBuffer", kind_VkBuffer, srcBuffer)
	held[#held + 1] = srcBuffer.cell
	a2 = srcBuffer.cell.pointer
	local a3
	core.handle("vkCmdCopyBufferToImage.dstImage", kind_VkImage, dstImage)
	held[#held + 1] = dstImage.cell
	a3 = dstImage.cell.pointer
	local a4 = 7
	local a5 = #pRegions
	local a6
	core.some("vkCmdCopyBufferToImage.pRegions", pRegions, 1, 1024)
	do
		local list, count = core.scratch(type_VkBufferImageCopy, #pRegions), #pRegions
		for i = 1, count do
			put_VkBufferImageCopy(list[i - 1], pRegions[i], held)
		end
		a6 = list
	end
	local whose = core.card.whose("vkCmdCopyBufferToImage", held)
	call_vkCmdCopyBufferToImage(a1, a2, a3, a4, a5, a6)
	for i = 1, #held do core.needs(commandBuffer.cell, held[i]) end
end
]==],
vkCmdCopyImage = [==[
local core, library = ...
local kind_VkCommandBuffer = library.kinds.VkCommandBuffer
local kind_VkImage = library.kinds.VkImage
local type_VkImageCopy = core.struct(library, "@VkImageCopy")
local function put_VkImageSubresourceLayers(p, v, held)
	p.aspectMask = 1
	p.layerCount = 1
end
local function put_VkOffset3D(p, v, held)
	if type(v) ~= "table" then core.refuse("VkOffset3D", "a record", v) end
	core.whole("VkOffset3D.x", v.x, -2147483648, 2147483647)
	p.x = v.x
	core.whole("VkOffset3D.y", v.y, -2147483648, 2147483647)
	p.y = v.y
end
local function put_VkExtent3D(p, v, held)
	if type(v) ~= "table" then core.refuse("VkExtent3D", "a record", v) end
	core.whole("VkExtent3D.width", v.width, 1, 4294967295)
	p.width = v.width
	core.whole("VkExtent3D.height", v.height, 1, 4294967295)
	p.height = v.height
	p.depth = 1
end
local function put_VkImageCopy(p, v, held)
	if type(v) ~= "table" then core.refuse("VkImageCopy", "a record", v) end
	put_VkImageSubresourceLayers(p.srcSubresource, nil, held)
	put_VkOffset3D(p.srcOffset, v.srcOffset, held)
	put_VkImageSubresourceLayers(p.dstSubresource, nil, held)
	put_VkOffset3D(p.dstOffset, v.dstOffset, held)
	put_VkExtent3D(p.extent, v.extent, held)
end
local call_vkCmdCopyImage = core.through(library, "vkCmdCopyImage", "void (*)(void *, void *, int32_t, void *, int32_t, uint32_t, const void *)")
return function(commandBuffer, srcImage, dstImage, pRegions)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkCmdCopyImage.commandBuffer", kind_VkCommandBuffer, commandBuffer)
	held[#held + 1] = commandBuffer.cell
	a1 = commandBuffer.cell.pointer
	local a2
	core.handle("vkCmdCopyImage.srcImage", kind_VkImage, srcImage)
	held[#held + 1] = srcImage.cell
	a2 = srcImage.cell.pointer
	local a3 = 6
	local a4
	core.handle("vkCmdCopyImage.dstImage", kind_VkImage, dstImage)
	held[#held + 1] = dstImage.cell
	a4 = dstImage.cell.pointer
	local a5 = 7
	local a6 = #pRegions
	local a7
	core.some("vkCmdCopyImage.pRegions", pRegions, 1, 1024)
	do
		local list, count = core.scratch(type_VkImageCopy, #pRegions), #pRegions
		for i = 1, count do
			put_VkImageCopy(list[i - 1], pRegions[i], held)
		end
		a7 = list
	end
	local whose = core.card.whose("vkCmdCopyImage", held)
	call_vkCmdCopyImage(a1, a2, a3, a4, a5, a6, a7)
	for i = 1, #held do core.needs(commandBuffer.cell, held[i]) end
end
]==],
vkCmdCopyImageToBuffer = [==[
local core, library = ...
local kind_VkCommandBuffer = library.kinds.VkCommandBuffer
local kind_VkImage = library.kinds.VkImage
local kind_VkBuffer = library.kinds.VkBuffer
local type_VkBufferImageCopy = core.struct(library, "@VkBufferImageCopy")
local function put_VkImageSubresourceLayers(p, v, held)
	p.aspectMask = 1
	p.layerCount = 1
end
local function put_VkOffset3D(p, v, held)
	if type(v) ~= "table" then core.refuse("VkOffset3D", "a record", v) end
	core.whole("VkOffset3D.x", v.x, -2147483648, 2147483647)
	p.x = v.x
	core.whole("VkOffset3D.y", v.y, -2147483648, 2147483647)
	p.y = v.y
end
local function put_VkExtent3D(p, v, held)
	if type(v) ~= "table" then core.refuse("VkExtent3D", "a record", v) end
	core.whole("VkExtent3D.width", v.width, 1, 4294967295)
	p.width = v.width
	core.whole("VkExtent3D.height", v.height, 1, 4294967295)
	p.height = v.height
	p.depth = 1
end
local function put_VkBufferImageCopy(p, v, held)
	if type(v) ~= "table" then core.refuse("VkBufferImageCopy", "a record", v) end
	core.whole("VkBufferImageCopy.bufferOffset", v.bufferOffset, 0, 9007199254740991)
	p.bufferOffset = v.bufferOffset
	put_VkImageSubresourceLayers(p.imageSubresource, nil, held)
	put_VkOffset3D(p.imageOffset, v.imageOffset, held)
	put_VkExtent3D(p.imageExtent, v.imageExtent, held)
end
local call_vkCmdCopyImageToBuffer = core.through(library, "vkCmdCopyImageToBuffer", "void (*)(void *, void *, int32_t, void *, uint32_t, const void *)")
return function(commandBuffer, srcImage, dstBuffer, pRegions)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkCmdCopyImageToBuffer.commandBuffer", kind_VkCommandBuffer, commandBuffer)
	held[#held + 1] = commandBuffer.cell
	a1 = commandBuffer.cell.pointer
	local a2
	core.handle("vkCmdCopyImageToBuffer.srcImage", kind_VkImage, srcImage)
	held[#held + 1] = srcImage.cell
	a2 = srcImage.cell.pointer
	local a3 = 6
	local a4
	core.handle("vkCmdCopyImageToBuffer.dstBuffer", kind_VkBuffer, dstBuffer)
	held[#held + 1] = dstBuffer.cell
	a4 = dstBuffer.cell.pointer
	local a5 = #pRegions
	local a6
	core.some("vkCmdCopyImageToBuffer.pRegions", pRegions, 1, 1024)
	do
		local list, count = core.scratch(type_VkBufferImageCopy, #pRegions), #pRegions
		for i = 1, count do
			put_VkBufferImageCopy(list[i - 1], pRegions[i], held)
		end
		a6 = list
	end
	local whose = core.card.whose("vkCmdCopyImageToBuffer", held)
	call_vkCmdCopyImageToBuffer(a1, a2, a3, a4, a5, a6)
	for i = 1, #held do core.needs(commandBuffer.cell, held[i]) end
end
]==],
vkCmdDraw = [==[
local core, library = ...
local kind_VkCommandBuffer = library.kinds.VkCommandBuffer
local call_vkCmdDraw = core.through(library, "vkCmdDraw", "void (*)(void *, uint32_t, uint32_t, uint32_t, uint32_t)")
return function(commandBuffer, vertexCount, instanceCount, firstInstance)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkCmdDraw.commandBuffer", kind_VkCommandBuffer, commandBuffer)
	held[#held + 1] = commandBuffer.cell
	a1 = commandBuffer.cell.pointer
	local a2
	core.whole("vkCmdDraw.vertexCount", vertexCount, 1, 4294967295)
	a2 = vertexCount
	local a3
	core.whole("vkCmdDraw.instanceCount", instanceCount, 1, 4294967295)
	a3 = instanceCount
	local a4 = 0
	local a5
	core.whole("vkCmdDraw.firstInstance", firstInstance, 0, 4294967295)
	a5 = firstInstance
	local whose = core.card.whose("vkCmdDraw", held)
	call_vkCmdDraw(a1, a2, a3, a4, a5)
	for i = 1, #held do core.needs(commandBuffer.cell, held[i]) end
end
]==],
vkCmdDrawIndexed = [==[
local core, library = ...
local kind_VkCommandBuffer = library.kinds.VkCommandBuffer
local call_vkCmdDrawIndexed = core.through(library, "vkCmdDrawIndexed", "void (*)(void *, uint32_t, uint32_t, uint32_t, int32_t, uint32_t)")
return function(commandBuffer, indexCount, instanceCount, firstIndex)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkCmdDrawIndexed.commandBuffer", kind_VkCommandBuffer, commandBuffer)
	held[#held + 1] = commandBuffer.cell
	a1 = commandBuffer.cell.pointer
	local a2
	core.whole("vkCmdDrawIndexed.indexCount", indexCount, 1, 4294967295)
	a2 = indexCount
	local a3
	core.whole("vkCmdDrawIndexed.instanceCount", instanceCount, 1, 4294967295)
	a3 = instanceCount
	local a4
	core.whole("vkCmdDrawIndexed.firstIndex", firstIndex, 0, 4294967295)
	a4 = firstIndex
	local a5 = 0
	local a6 = 0
	local whose = core.card.whose("vkCmdDrawIndexed", held)
	call_vkCmdDrawIndexed(a1, a2, a3, a4, a5, a6)
	for i = 1, #held do core.needs(commandBuffer.cell, held[i]) end
end
]==],
vkCmdEndRenderPass = [==[
local core, library = ...
local kind_VkCommandBuffer = library.kinds.VkCommandBuffer
local call_vkCmdEndRenderPass = core.through(library, "vkCmdEndRenderPass", "void (*)(void *)")
return function(commandBuffer)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkCmdEndRenderPass.commandBuffer", kind_VkCommandBuffer, commandBuffer)
	held[#held + 1] = commandBuffer.cell
	a1 = commandBuffer.cell.pointer
	local whose = core.card.whose("vkCmdEndRenderPass", held)
	call_vkCmdEndRenderPass(a1)
	for i = 1, #held do core.needs(commandBuffer.cell, held[i]) end
end
]==],
vkCmdPipelineBarrier = [==[
local core, library = ...
local kind_VkCommandBuffer = library.kinds.VkCommandBuffer
local masks_VkPipelineStageFlags = { 1, 8, 128, 256, 512, 1024, 4096, 16384, 8192 }
local only_those = { [0] = true }
local type_VkBufferMemoryBarrier = core.struct(library, "@VkBufferMemoryBarrier")
local masks_VkAccessFlags = { 32, 128, 256, 2048, 4096, 8192, 512, 1024 }
local kind_VkBuffer = library.kinds.VkBuffer
local function put_VkBufferMemoryBarrier(p, v, held)
	if type(v) ~= "table" then core.refuse("VkBufferMemoryBarrier", "a record", v) end
	p.sType = 44
	core.flags("VkBufferMemoryBarrier.srcAccessMask", v.srcAccessMask, masks_VkAccessFlags, 0, only_those)
	p.srcAccessMask = v.srcAccessMask
	core.flags("VkBufferMemoryBarrier.dstAccessMask", v.dstAccessMask, masks_VkAccessFlags, 0, only_those)
	p.dstAccessMask = v.dstAccessMask
	p.srcQueueFamilyIndex = 4294967295
	p.dstQueueFamilyIndex = 4294967295
	core.handle("VkBufferMemoryBarrier.buffer", kind_VkBuffer, v.buffer)
	held[#held + 1] = v.buffer.cell
	p.buffer = v.buffer.cell.pointer
	p.size = core.bits(4294967295, 4294967295)
end
local type_VkImageMemoryBarrier = core.struct(library, "@VkImageMemoryBarrier")
local values_VkImageLayout = { [0] = true, [2] = true, [5] = true, [6] = true, [7] = true, [1] = true, [3] = true }
local kind_VkImage = library.kinds.VkImage
local masks_VkImageAspectFlags = { 1, 2 }
local function put_VkImageSubresourceRange(p, v, held)
	if type(v) ~= "table" then core.refuse("VkImageSubresourceRange", "a record", v) end
	core.flags("VkImageSubresourceRange.aspectMask", v.aspectMask, masks_VkImageAspectFlags, 0, only_those)
	core.right(v.aspectMask ~= 0, "VkImageSubresourceRange.aspectMask", "it needs at least one flag")
	p.aspectMask = v.aspectMask
	p.levelCount = 1
	p.layerCount = 1
end
local function put_VkImageMemoryBarrier(p, v, held)
	if type(v) ~= "table" then core.refuse("VkImageMemoryBarrier", "a record", v) end
	p.sType = 45
	core.flags("VkImageMemoryBarrier.srcAccessMask", v.srcAccessMask, masks_VkAccessFlags, 0, only_those)
	p.srcAccessMask = v.srcAccessMask
	core.flags("VkImageMemoryBarrier.dstAccessMask", v.dstAccessMask, masks_VkAccessFlags, 0, only_those)
	p.dstAccessMask = v.dstAccessMask
	core.choice("VkImageMemoryBarrier.oldLayout", v.oldLayout, values_VkImageLayout)
	p.oldLayout = v.oldLayout
	core.choice("VkImageMemoryBarrier.newLayout", v.newLayout, values_VkImageLayout)
	p.newLayout = v.newLayout
	core.whole("VkImageMemoryBarrier.srcQueueFamilyIndex", v.srcQueueFamilyIndex, 0, 4294967295)
	p.srcQueueFamilyIndex = v.srcQueueFamilyIndex
	core.whole("VkImageMemoryBarrier.dstQueueFamilyIndex", v.dstQueueFamilyIndex, 0, 4294967295)
	p.dstQueueFamilyIndex = v.dstQueueFamilyIndex
	core.handle("VkImageMemoryBarrier.image", kind_VkImage, v.image)
	held[#held + 1] = v.image.cell
	p.image = v.image.cell.pointer
	put_VkImageSubresourceRange(p.subresourceRange, v.subresourceRange, held)
end
local call_vkCmdPipelineBarrier = core.through(library, "vkCmdPipelineBarrier", "void (*)(void *, uint32_t, uint32_t, uint32_t, uint32_t, const void *, uint32_t, const void *, uint32_t, const void *)")
return function(commandBuffer, srcStageMask, dstStageMask, pBufferMemoryBarriers, pImageMemoryBarriers)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkCmdPipelineBarrier.commandBuffer", kind_VkCommandBuffer, commandBuffer)
	held[#held + 1] = commandBuffer.cell
	a1 = commandBuffer.cell.pointer
	local a2
	core.flags("vkCmdPipelineBarrier.srcStageMask", srcStageMask, masks_VkPipelineStageFlags, 0, only_those)
	core.right(srcStageMask ~= 0, "vkCmdPipelineBarrier.srcStageMask", "it needs at least one flag")
	a2 = srcStageMask
	local a3
	core.flags("vkCmdPipelineBarrier.dstStageMask", dstStageMask, masks_VkPipelineStageFlags, 0, only_those)
	core.right(dstStageMask ~= 0, "vkCmdPipelineBarrier.dstStageMask", "it needs at least one flag")
	a3 = dstStageMask
	local a4 = 0
	local a5 = 0
	local a6 = nil
	local a7 = #pBufferMemoryBarriers
	local a8
	core.some("vkCmdPipelineBarrier.pBufferMemoryBarriers", pBufferMemoryBarriers, 0, 1024)
	do
		local list, count = core.scratch(type_VkBufferMemoryBarrier, #pBufferMemoryBarriers), #pBufferMemoryBarriers
		for i = 1, count do
			put_VkBufferMemoryBarrier(list[i - 1], pBufferMemoryBarriers[i], held)
		end
		a8 = list
	end
	local a9 = #pImageMemoryBarriers
	local a10
	core.some("vkCmdPipelineBarrier.pImageMemoryBarriers", pImageMemoryBarriers, 0, 1024)
	do
		local list, count = core.scratch(type_VkImageMemoryBarrier, #pImageMemoryBarriers), #pImageMemoryBarriers
		for i = 1, count do
			put_VkImageMemoryBarrier(list[i - 1], pImageMemoryBarriers[i], held)
		end
		a10 = list
	end
	local whose = core.card.whose("vkCmdPipelineBarrier", held)
	call_vkCmdPipelineBarrier(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10)
	for i = 1, #held do core.needs(commandBuffer.cell, held[i]) end
end
]==],
vkCmdPushConstants = [==[
local core, library = ...
local kind_VkCommandBuffer = library.kinds.VkCommandBuffer
local kind_VkPipelineLayout = library.kinds.VkPipelineLayout
local call_vkCmdPushConstants = core.through(library, "vkCmdPushConstants", "void (*)(void *, void *, uint32_t, uint32_t, uint32_t, const void *)")
return function(commandBuffer, layout, pValues)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkCmdPushConstants.commandBuffer", kind_VkCommandBuffer, commandBuffer)
	held[#held + 1] = commandBuffer.cell
	a1 = commandBuffer.cell.pointer
	local a2
	core.handle("vkCmdPushConstants.layout", kind_VkPipelineLayout, layout)
	held[#held + 1] = layout.cell
	a2 = layout.cell.pointer
	local a3 = 17
	local a4 = 0
	local a5 = pValues:size()
	local a6
	core.memory("vkCmdPushConstants.pValues", library.layouts.Bytes, pValues, 4)
	a6 = core.scratch_bytes(pValues)
	local whose = core.card.whose("vkCmdPushConstants", held)
	call_vkCmdPushConstants(a1, a2, a3, a4, a5, a6)
	for i = 1, #held do core.needs(commandBuffer.cell, held[i]) end
end
]==],
vkCmdSetScissor = [==[
local core, library = ...
local kind_VkCommandBuffer = library.kinds.VkCommandBuffer
local type_VkRect2D = core.struct(library, "@VkRect2D")
local function put_VkOffset2D(p, v, held)
	if type(v) ~= "table" then core.refuse("VkOffset2D", "a record", v) end
	core.whole("VkOffset2D.x", v.x, -2147483648, 2147483647)
	p.x = v.x
	core.whole("VkOffset2D.y", v.y, -2147483648, 2147483647)
	p.y = v.y
end
local function put_VkExtent2D(p, v, held)
	if type(v) ~= "table" then core.refuse("VkExtent2D", "a record", v) end
	core.whole("VkExtent2D.width", v.width, 1, 4294967295)
	p.width = v.width
	core.whole("VkExtent2D.height", v.height, 1, 4294967295)
	p.height = v.height
end
local function put_VkRect2D(p, v, held)
	if type(v) ~= "table" then core.refuse("VkRect2D", "a record", v) end
	put_VkOffset2D(p.offset, v.offset, held)
	put_VkExtent2D(p.extent, v.extent, held)
end
local call_vkCmdSetScissor = core.through(library, "vkCmdSetScissor", "void (*)(void *, uint32_t, uint32_t, const void *)")
return function(commandBuffer, pScissors)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkCmdSetScissor.commandBuffer", kind_VkCommandBuffer, commandBuffer)
	held[#held + 1] = commandBuffer.cell
	a1 = commandBuffer.cell.pointer
	local a2 = 0
	local a3 = #pScissors
	local a4
	core.some("vkCmdSetScissor.pScissors", pScissors, 1, 1024)
	do
		local list, count = core.scratch(type_VkRect2D, #pScissors), #pScissors
		for i = 1, count do
			put_VkRect2D(list[i - 1], pScissors[i], held)
		end
		a4 = list
	end
	local whose = core.card.whose("vkCmdSetScissor", held)
	call_vkCmdSetScissor(a1, a2, a3, a4)
	for i = 1, #held do core.needs(commandBuffer.cell, held[i]) end
end
]==],
vkCmdSetViewport = [==[
local core, library = ...
local kind_VkCommandBuffer = library.kinds.VkCommandBuffer
local type_VkViewport = core.struct(library, "@VkViewport")
local function put_VkViewport(p, v, held)
	if type(v) ~= "table" then core.refuse("VkViewport", "a record", v) end
	core.float("VkViewport.width", v.width, 1, 16777216)
	p.width = v.width
	core.float("VkViewport.height", v.height, 1, 16777216)
	p.height = v.height
	p.maxDepth = 1
end
local call_vkCmdSetViewport = core.through(library, "vkCmdSetViewport", "void (*)(void *, uint32_t, uint32_t, const void *)")
return function(commandBuffer, pViewports)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkCmdSetViewport.commandBuffer", kind_VkCommandBuffer, commandBuffer)
	held[#held + 1] = commandBuffer.cell
	a1 = commandBuffer.cell.pointer
	local a2 = 0
	local a3 = #pViewports
	local a4
	core.some("vkCmdSetViewport.pViewports", pViewports, 1, 1024)
	do
		local list, count = core.scratch(type_VkViewport, #pViewports), #pViewports
		for i = 1, count do
			put_VkViewport(list[i - 1], pViewports[i], held)
		end
		a4 = list
	end
	local whose = core.card.whose("vkCmdSetViewport", held)
	call_vkCmdSetViewport(a1, a2, a3, a4)
	for i = 1, #held do core.needs(commandBuffer.cell, held[i]) end
end
]==],
vkCreateBuffer = [==[
local core, library = ...
local kind_VkDevice = library.kinds.VkDevice
local masks_VkBufferUsageFlags = { 1, 2, 32, 64 }
local only_those = { [0] = true }
local function put_VkBufferCreateInfo(p, v, held)
	if type(v) ~= "table" then core.refuse("VkBufferCreateInfo", "a record", v) end
	p.sType = 12
	core.whole("VkBufferCreateInfo.size", v.size, 1, 9007199254740991)
	p.size = v.size
	core.flags("VkBufferCreateInfo.usage", v.usage, masks_VkBufferUsageFlags, 0, only_those)
	core.right(v.usage ~= 0, "VkBufferCreateInfo.usage", "it needs at least one flag")
	p.usage = v.usage
	p.sharingMode = 0
end
local type_VkBufferCreateInfo = core.struct(library, "@VkBufferCreateInfo")
local type_address = core.struct(library, "void *")
local call_vkCreateBuffer = core.through(library, "vkCreateBuffer", "int32_t (*)(void *, const void *, const void *, const void *)")
local kind_VkBuffer = library.kinds.VkBuffer
local call_vkDestroyBuffer = core.through(library, "vkDestroyBuffer", "void (*)(void *, void *, const void *)")
return function(device, pCreateInfo)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkCreateBuffer.device", kind_VkDevice, device)
	held[#held + 1] = device.cell
	a1 = device.cell.pointer
	local a2
	do
		local one = core.scratch(type_VkBufferCreateInfo, 1)
		put_VkBufferCreateInfo(one[0], pCreateInfo, held)
		a2 = one
	end
	local a3 = nil
	local a4 = core.scratch(type_address, 1)
	local whose = core.card.whose("vkCreateBuffer", held)
	local code = call_vkCreateBuffer(a1, a2, a3, a4)
	if code < 0 then return nil, code end
	local ending = { symbol = "vkDestroyBuffer", call = function(object)
		call_vkDestroyBuffer(a1, object, nil)
	end }
	local result = core.made(kind_VkBuffer, a4[0], ending, held)
	core.card.belongs(result, whose)
	return result
end
]==],
vkCreateCommandPool = [==[
local core, library = ...
local kind_VkDevice = library.kinds.VkDevice
local function put_VkCommandPoolCreateInfo(p, v, held)
	if type(v) ~= "table" then core.refuse("VkCommandPoolCreateInfo", "a record", v) end
	p.sType = 39
	p.flags = 1
	core.whole("VkCommandPoolCreateInfo.queueFamilyIndex", v.queueFamilyIndex, 0, 4294967295)
	p.queueFamilyIndex = v.queueFamilyIndex
end
local type_VkCommandPoolCreateInfo = core.struct(library, "@VkCommandPoolCreateInfo")
local type_address = core.struct(library, "void *")
local call_vkCreateCommandPool = core.through(library, "vkCreateCommandPool", "int32_t (*)(void *, const void *, const void *, const void *)")
local kind_VkCommandPool = library.kinds.VkCommandPool
local call_vkDestroyCommandPool = core.through(library, "vkDestroyCommandPool", "void (*)(void *, void *, const void *)")
return function(device, pCreateInfo)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkCreateCommandPool.device", kind_VkDevice, device)
	held[#held + 1] = device.cell
	a1 = device.cell.pointer
	local a2
	do
		local one = core.scratch(type_VkCommandPoolCreateInfo, 1)
		put_VkCommandPoolCreateInfo(one[0], pCreateInfo, held)
		a2 = one
	end
	local a3 = nil
	local a4 = core.scratch(type_address, 1)
	local whose = core.card.whose("vkCreateCommandPool", held)
	local code = call_vkCreateCommandPool(a1, a2, a3, a4)
	if code < 0 then return nil, code end
	local ending = { symbol = "vkDestroyCommandPool", call = function(object)
		call_vkDestroyCommandPool(a1, object, nil)
	end }
	local result = core.made(kind_VkCommandPool, a4[0], ending, held)
	core.card.belongs(result, whose)
	return result
end
]==],
vkCreateDescriptorPool = [==[
local core, library = ...
local kind_VkDevice = library.kinds.VkDevice
local type_VkDescriptorPoolSize = core.struct(library, "@VkDescriptorPoolSize")
local values_VkDescriptorType = { [2] = true, [7] = true }
local function put_VkDescriptorPoolSize(p, v, held)
	if type(v) ~= "table" then core.refuse("VkDescriptorPoolSize", "a record", v) end
	core.choice("VkDescriptorPoolSize.type", v.type, values_VkDescriptorType)
	p.type = v.type
	core.whole("VkDescriptorPoolSize.descriptorCount", v.descriptorCount, 1, 4294967295)
	p.descriptorCount = v.descriptorCount
end
local function put_VkDescriptorPoolCreateInfo(p, v, held)
	if type(v) ~= "table" then core.refuse("VkDescriptorPoolCreateInfo", "a record", v) end
	p.sType = 33
	p.maxSets = 1
	core.some("VkDescriptorPoolCreateInfo.pPoolSizes", v.pPoolSizes, 1, 64)
	do
		local list, count = core.scratch(type_VkDescriptorPoolSize, #v.pPoolSizes), #v.pPoolSizes
		for i = 1, count do
			put_VkDescriptorPoolSize(list[i - 1], v.pPoolSizes[i], held)
		end
		p.pPoolSizes = list
		p.poolSizeCount = count
	end
end
local type_VkDescriptorPoolCreateInfo = core.struct(library, "@VkDescriptorPoolCreateInfo")
local type_address = core.struct(library, "void *")
local call_vkCreateDescriptorPool = core.through(library, "vkCreateDescriptorPool", "int32_t (*)(void *, const void *, const void *, const void *)")
local kind_VkDescriptorPool = library.kinds.VkDescriptorPool
local call_vkDestroyDescriptorPool = core.through(library, "vkDestroyDescriptorPool", "void (*)(void *, void *, const void *)")
return function(device, pCreateInfo)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkCreateDescriptorPool.device", kind_VkDevice, device)
	held[#held + 1] = device.cell
	a1 = device.cell.pointer
	local a2
	do
		local one = core.scratch(type_VkDescriptorPoolCreateInfo, 1)
		put_VkDescriptorPoolCreateInfo(one[0], pCreateInfo, held)
		a2 = one
	end
	local a3 = nil
	local a4 = core.scratch(type_address, 1)
	local whose = core.card.whose("vkCreateDescriptorPool", held)
	local code = call_vkCreateDescriptorPool(a1, a2, a3, a4)
	if code < 0 then return nil, code end
	local ending = { symbol = "vkDestroyDescriptorPool", call = function(object)
		call_vkDestroyDescriptorPool(a1, object, nil)
	end }
	local result = core.made(kind_VkDescriptorPool, a4[0], ending, held)
	core.card.belongs(result, whose)
	return result
end
]==],
vkCreateDescriptorSetLayout = [==[
local core, library = ...
local kind_VkDevice = library.kinds.VkDevice
local type_VkDescriptorSetLayoutBinding = core.struct(library, "@VkDescriptorSetLayoutBinding")
local values_VkDescriptorType = { [2] = true, [7] = true }
local masks_VkShaderStageFlags = { 1, 16 }
local only_those = { [0] = true }
local function put_VkDescriptorSetLayoutBinding(p, v, held)
	if type(v) ~= "table" then core.refuse("VkDescriptorSetLayoutBinding", "a record", v) end
	core.whole("VkDescriptorSetLayoutBinding.binding", v.binding, 0, 4294967295)
	p.binding = v.binding
	core.choice("VkDescriptorSetLayoutBinding.descriptorType", v.descriptorType, values_VkDescriptorType)
	p.descriptorType = v.descriptorType
	p.descriptorCount = 1
	core.flags("VkDescriptorSetLayoutBinding.stageFlags", v.stageFlags, masks_VkShaderStageFlags, 0, only_those)
	core.right(v.stageFlags ~= 0, "VkDescriptorSetLayoutBinding.stageFlags", "it needs at least one flag")
	p.stageFlags = v.stageFlags
end
local function put_VkDescriptorSetLayoutCreateInfo(p, v, held)
	if type(v) ~= "table" then core.refuse("VkDescriptorSetLayoutCreateInfo", "a record", v) end
	p.sType = 32
	core.some("VkDescriptorSetLayoutCreateInfo.pBindings", v.pBindings, 1, 64)
	do
		local list, count = core.scratch(type_VkDescriptorSetLayoutBinding, #v.pBindings), #v.pBindings
		for i = 1, count do
			put_VkDescriptorSetLayoutBinding(list[i - 1], v.pBindings[i], held)
		end
		p.pBindings = list
		p.bindingCount = count
	end
end
local type_VkDescriptorSetLayoutCreateInfo = core.struct(library, "@VkDescriptorSetLayoutCreateInfo")
local type_address = core.struct(library, "void *")
local call_vkCreateDescriptorSetLayout = core.through(library, "vkCreateDescriptorSetLayout", "int32_t (*)(void *, const void *, const void *, const void *)")
local kind_VkDescriptorSetLayout = library.kinds.VkDescriptorSetLayout
local call_vkDestroyDescriptorSetLayout = core.through(library, "vkDestroyDescriptorSetLayout", "void (*)(void *, void *, const void *)")
return function(device, pCreateInfo)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkCreateDescriptorSetLayout.device", kind_VkDevice, device)
	held[#held + 1] = device.cell
	a1 = device.cell.pointer
	local a2
	do
		local one = core.scratch(type_VkDescriptorSetLayoutCreateInfo, 1)
		put_VkDescriptorSetLayoutCreateInfo(one[0], pCreateInfo, held)
		a2 = one
	end
	local a3 = nil
	local a4 = core.scratch(type_address, 1)
	local whose = core.card.whose("vkCreateDescriptorSetLayout", held)
	local code = call_vkCreateDescriptorSetLayout(a1, a2, a3, a4)
	if code < 0 then return nil, code end
	local ending = { symbol = "vkDestroyDescriptorSetLayout", call = function(object)
		call_vkDestroyDescriptorSetLayout(a1, object, nil)
	end }
	local result = core.made(kind_VkDescriptorSetLayout, a4[0], ending, held)
	core.card.belongs(result, whose)
	return result
end
]==],
vkCreateDevice = [==[
local core, library = ...
local kind_VkPhysicalDevice = library.kinds.VkPhysicalDevice
local type_VkDeviceQueueCreateInfo = core.struct(library, "@VkDeviceQueueCreateInfo")
local type_float = core.struct(library, "float")
local function put_VkDeviceQueueCreateInfo(p, v, held)
	if type(v) ~= "table" then core.refuse("VkDeviceQueueCreateInfo", "a record", v) end
	p.sType = 2
	core.whole("VkDeviceQueueCreateInfo.queueFamilyIndex", v.queueFamilyIndex, 0, 4294967295)
	p.queueFamilyIndex = v.queueFamilyIndex
	core.some("VkDeviceQueueCreateInfo.pQueuePriorities", v.pQueuePriorities, 1, 64)
	do
		local list, count = core.scratch(type_float, #v.pQueuePriorities), #v.pQueuePriorities
		for i = 1, count do
			core.float("VkDeviceQueueCreateInfo.pQueuePriorities", v.pQueuePriorities[i], 0, 16777216)
			list[i - 1] = v.pQueuePriorities[i]
		end
		p.pQueuePriorities = list
		p.queueCount = count
	end
end
local type_address = core.struct(library, "void *")
local extensions = { VK_KHR_image_format_list = true, VK_EXT_image_drm_format_modifier = true, VK_KHR_external_memory_fd = true, VK_EXT_external_memory_dma_buf = true, VK_KHR_external_semaphore_fd = true, VK_EXT_queue_family_foreign = true, VK_EXT_physical_device_drm = true }
local function put_VkPhysicalDeviceFeatures(p, v, held)
	p.robustBufferAccess = 1
end
local type_VkPhysicalDeviceFeatures = core.struct(library, "@VkPhysicalDeviceFeatures")
local function put_VkDeviceCreateInfo(p, v, held)
	if type(v) ~= "table" then core.refuse("VkDeviceCreateInfo", "a record", v) end
	p.sType = 3
	core.some("VkDeviceCreateInfo.pQueueCreateInfos", v.pQueueCreateInfos, 1, 64)
	do
		local list, count = core.scratch(type_VkDeviceQueueCreateInfo, #v.pQueueCreateInfos), #v.pQueueCreateInfos
		for i = 1, count do
			put_VkDeviceQueueCreateInfo(list[i - 1], v.pQueueCreateInfos[i], held)
		end
		p.pQueueCreateInfos = list
		p.queueCreateInfoCount = count
	end
	core.some("VkDeviceCreateInfo.ppEnabledExtensionNames", v.ppEnabledExtensionNames, 0, 64)
	local names = core.scratch(type_address, #v.ppEnabledExtensionNames)
	for i, one in ipairs(v.ppEnabledExtensionNames) do
		core.right(extensions[one], "VkDeviceCreateInfo.ppEnabledExtensionNames", "it isn't one of chosen.lua's")
		names[i - 1] = core.scratch_text(one)
	end
	p.ppEnabledExtensionNames = names
	p.enabledExtensionCount = #v.ppEnabledExtensionNames
	do
		local one = core.scratch(type_VkPhysicalDeviceFeatures, 1)
		put_VkPhysicalDeviceFeatures(one[0], v.pEnabledFeatures, held)
		p.pEnabledFeatures = one
	end
end
local type_VkDeviceCreateInfo = core.struct(library, "@VkDeviceCreateInfo")
local call_vkCreateDevice = core.through(library, "vkCreateDevice", "int32_t (*)(void *, const void *, const void *, const void *)")
local kind_VkDevice = library.kinds.VkDevice
local call_vkDestroyDevice = core.through(library, "vkDestroyDevice", "void (*)(void *, const void *)")
return function(physicalDevice, pCreateInfo)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkCreateDevice.physicalDevice", kind_VkPhysicalDevice, physicalDevice)
	held[#held + 1] = physicalDevice.cell
	a1 = physicalDevice.cell.pointer
	local a2
	do
		local one = core.scratch(type_VkDeviceCreateInfo, 1)
		put_VkDeviceCreateInfo(one[0], pCreateInfo, held)
		a2 = one
	end
	local a3 = nil
	local a4 = core.scratch(type_address, 1)
	local whose = core.card.whose("vkCreateDevice", held)
	local code = call_vkCreateDevice(a1, a2, a3, a4)
	if code < 0 then return nil, code end
	local ending = { symbol = "vkDestroyDevice", call = function(object)
		call_vkDestroyDevice(object, nil)
	end }
	local result = core.made(kind_VkDevice, a4[0], ending, held)
	core.card.belongs(result, whose)
	return result
end
]==],
vkCreateFence = [==[
local core, library = ...
local kind_VkDevice = library.kinds.VkDevice
local function put_VkFenceCreateInfo(p, v, held)
	p.sType = 8
end
local type_VkFenceCreateInfo = core.struct(library, "@VkFenceCreateInfo")
local type_address = core.struct(library, "void *")
local call_vkCreateFence = core.through(library, "vkCreateFence", "int32_t (*)(void *, const void *, const void *, const void *)")
local kind_VkFence = library.kinds.VkFence
local call_vkDestroyFence = core.through(library, "vkDestroyFence", "void (*)(void *, void *, const void *)")
local call_vkWaitForFences = core.through(library, "vkWaitForFences", "int32_t (*)(void *, uint32_t, const void *, uint32_t, uint64_t)")
return function(device, pCreateInfo)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkCreateFence.device", kind_VkDevice, device)
	held[#held + 1] = device.cell
	a1 = device.cell.pointer
	local a2
	do
		local one = core.scratch(type_VkFenceCreateInfo, 1)
		put_VkFenceCreateInfo(one[0], pCreateInfo, held)
		a2 = one
	end
	local a3 = nil
	local a4 = core.scratch(type_address, 1)
	local whose = core.card.whose("vkCreateFence", held)
	local code = call_vkCreateFence(a1, a2, a3, a4)
	if code < 0 then return nil, code end
	local cell
	local ending = { symbol = "vkDestroyFence", call = function(object)
		if core.card.pending[cell] then call_vkWaitForFences(a1, 1, core.placed(object), 1, core.bits(4294967295, 4294967295)) end
		call_vkDestroyFence(a1, object, nil)
	end }
	local result = core.made(kind_VkFence, a4[0], ending, held)
	core.card.belongs(result, whose)
	cell = result.cell
	return result
end
]==],
vkCreateFramebuffer = [==[
local core, library = ...
local kind_VkDevice = library.kinds.VkDevice
local kind_VkRenderPass = library.kinds.VkRenderPass
local type_address = core.struct(library, "void *")
local kind_VkImageView = library.kinds.VkImageView
local function put_VkFramebufferCreateInfo(p, v, held)
	if type(v) ~= "table" then core.refuse("VkFramebufferCreateInfo", "a record", v) end
	p.sType = 37
	core.handle("VkFramebufferCreateInfo.renderPass", kind_VkRenderPass, v.renderPass)
	held[#held + 1] = v.renderPass.cell
	p.renderPass = v.renderPass.cell.pointer
	core.some("VkFramebufferCreateInfo.pAttachments", v.pAttachments, 1, 64)
	do
		local list, count = core.scratch(type_address, #v.pAttachments), #v.pAttachments
		for i = 1, count do
			core.handle("VkFramebufferCreateInfo.pAttachments", kind_VkImageView, v.pAttachments[i])
			held[#held + 1] = v.pAttachments[i].cell
			list[i - 1] = v.pAttachments[i].cell.pointer
		end
		p.pAttachments = list
		p.attachmentCount = count
	end
	core.whole("VkFramebufferCreateInfo.width", v.width, 1, 4294967295)
	p.width = v.width
	core.whole("VkFramebufferCreateInfo.height", v.height, 1, 4294967295)
	p.height = v.height
	p.layers = 1
end
local type_VkFramebufferCreateInfo = core.struct(library, "@VkFramebufferCreateInfo")
local call_vkCreateFramebuffer = core.through(library, "vkCreateFramebuffer", "int32_t (*)(void *, const void *, const void *, const void *)")
local kind_VkFramebuffer = library.kinds.VkFramebuffer
local call_vkDestroyFramebuffer = core.through(library, "vkDestroyFramebuffer", "void (*)(void *, void *, const void *)")
return function(device, pCreateInfo)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkCreateFramebuffer.device", kind_VkDevice, device)
	held[#held + 1] = device.cell
	a1 = device.cell.pointer
	local a2
	do
		local one = core.scratch(type_VkFramebufferCreateInfo, 1)
		put_VkFramebufferCreateInfo(one[0], pCreateInfo, held)
		a2 = one
	end
	local a3 = nil
	local a4 = core.scratch(type_address, 1)
	local whose = core.card.whose("vkCreateFramebuffer", held)
	local code = call_vkCreateFramebuffer(a1, a2, a3, a4)
	if code < 0 then return nil, code end
	local ending = { symbol = "vkDestroyFramebuffer", call = function(object)
		call_vkDestroyFramebuffer(a1, object, nil)
	end }
	local result = core.made(kind_VkFramebuffer, a4[0], ending, held)
	core.card.belongs(result, whose)
	return result
end
]==],
vkCreateGraphicsPipelines = [==[
local core, library = ...
local kind_VkDevice = library.kinds.VkDevice
local type_VkGraphicsPipelineCreateInfo = core.struct(library, "@VkGraphicsPipelineCreateInfo")
local type_VkPipelineShaderStageCreateInfo = core.struct(library, "@VkPipelineShaderStageCreateInfo")
local values_VkShaderStageFlagBits = { [1] = true, [16] = true }
local kind_VkShaderModule = library.kinds.VkShaderModule
local function put_VkPipelineShaderStageCreateInfo(p, v, held)
	if type(v) ~= "table" then core.refuse("VkPipelineShaderStageCreateInfo", "a record", v) end
	p.sType = 18
	core.choice("VkPipelineShaderStageCreateInfo.stage", v.stage, values_VkShaderStageFlagBits)
	p.stage = v.stage
	core.handle("VkPipelineShaderStageCreateInfo.module", kind_VkShaderModule, v.module)
	held[#held + 1] = v.module.cell
	p.module = v.module.cell.pointer
	p.pName = core.scratch_text("main")
end
local function put_VkPipelineVertexInputStateCreateInfo(p, v, held)
	p.sType = 19
end
local type_VkPipelineVertexInputStateCreateInfo = core.struct(library, "@VkPipelineVertexInputStateCreateInfo")
local values_VkPrimitiveTopology = { [4] = true, [3] = true }
local function put_VkPipelineInputAssemblyStateCreateInfo(p, v, held)
	if type(v) ~= "table" then core.refuse("VkPipelineInputAssemblyStateCreateInfo", "a record", v) end
	p.sType = 20
	core.choice("VkPipelineInputAssemblyStateCreateInfo.topology", v.topology, values_VkPrimitiveTopology)
	p.topology = v.topology
end
local type_VkPipelineInputAssemblyStateCreateInfo = core.struct(library, "@VkPipelineInputAssemblyStateCreateInfo")
local function put_VkPipelineViewportStateCreateInfo(p, v, held)
	p.sType = 22
	p.viewportCount = 1
	p.scissorCount = 1
end
local type_VkPipelineViewportStateCreateInfo = core.struct(library, "@VkPipelineViewportStateCreateInfo")
local function put_VkPipelineRasterizationStateCreateInfo(p, v, held)
	p.sType = 23
	p.lineWidth = 1
end
local type_VkPipelineRasterizationStateCreateInfo = core.struct(library, "@VkPipelineRasterizationStateCreateInfo")
local function put_VkPipelineMultisampleStateCreateInfo(p, v, held)
	p.sType = 24
	p.rasterizationSamples = 1
end
local type_VkPipelineMultisampleStateCreateInfo = core.struct(library, "@VkPipelineMultisampleStateCreateInfo")
local values_VkCompareOp = { [4] = true, [7] = true }
local function put_VkPipelineDepthStencilStateCreateInfo(p, v, held)
	if type(v) ~= "table" then core.refuse("VkPipelineDepthStencilStateCreateInfo", "a record", v) end
	p.sType = 25
	p.depthTestEnable = 1
	core.boolean("VkPipelineDepthStencilStateCreateInfo.depthWriteEnable", v.depthWriteEnable)
	p.depthWriteEnable = v.depthWriteEnable and 1 or 0
	core.choice("VkPipelineDepthStencilStateCreateInfo.depthCompareOp", v.depthCompareOp, values_VkCompareOp)
	p.depthCompareOp = v.depthCompareOp
end
local type_VkPipelineDepthStencilStateCreateInfo = core.struct(library, "@VkPipelineDepthStencilStateCreateInfo")
local type_VkPipelineColorBlendAttachmentState = core.struct(library, "@VkPipelineColorBlendAttachmentState")
local function put_VkPipelineColorBlendAttachmentState(p, v, held)
	if type(v) ~= "table" then core.refuse("VkPipelineColorBlendAttachmentState", "a record", v) end
	core.boolean("VkPipelineColorBlendAttachmentState.blendEnable", v.blendEnable)
	p.blendEnable = v.blendEnable and 1 or 0
	p.srcColorBlendFactor = 1
	p.dstColorBlendFactor = 7
	p.srcAlphaBlendFactor = 1
	p.dstAlphaBlendFactor = 7
	p.colorWriteMask = 15
end
local function put_VkPipelineColorBlendStateCreateInfo(p, v, held)
	if type(v) ~= "table" then core.refuse("VkPipelineColorBlendStateCreateInfo", "a record", v) end
	p.sType = 26
	core.some("VkPipelineColorBlendStateCreateInfo.pAttachments", v.pAttachments, 1, 64)
	do
		local list, count = core.scratch(type_VkPipelineColorBlendAttachmentState, #v.pAttachments), #v.pAttachments
		for i = 1, count do
			put_VkPipelineColorBlendAttachmentState(list[i - 1], v.pAttachments[i], held)
		end
		p.pAttachments = list
		p.attachmentCount = count
	end
end
local type_VkPipelineColorBlendStateCreateInfo = core.struct(library, "@VkPipelineColorBlendStateCreateInfo")
local type_int32t = core.struct(library, "int32_t")
local values_VkDynamicState = { [0] = true, [1] = true }
local function put_VkPipelineDynamicStateCreateInfo(p, v, held)
	if type(v) ~= "table" then core.refuse("VkPipelineDynamicStateCreateInfo", "a record", v) end
	p.sType = 27
	core.some("VkPipelineDynamicStateCreateInfo.pDynamicStates", v.pDynamicStates, 1, 64)
	do
		local list, count = core.scratch(type_int32t, #v.pDynamicStates), #v.pDynamicStates
		for i = 1, count do
			core.choice("VkPipelineDynamicStateCreateInfo.pDynamicStates", v.pDynamicStates[i], values_VkDynamicState)
			list[i - 1] = v.pDynamicStates[i]
		end
		p.pDynamicStates = list
		p.dynamicStateCount = count
	end
end
local type_VkPipelineDynamicStateCreateInfo = core.struct(library, "@VkPipelineDynamicStateCreateInfo")
local kind_VkPipelineLayout = library.kinds.VkPipelineLayout
local kind_VkRenderPass = library.kinds.VkRenderPass
local function put_VkGraphicsPipelineCreateInfo(p, v, held)
	if type(v) ~= "table" then core.refuse("VkGraphicsPipelineCreateInfo", "a record", v) end
	p.sType = 28
	core.some("VkGraphicsPipelineCreateInfo.pStages", v.pStages, 1, 64)
	do
		local list, count = core.scratch(type_VkPipelineShaderStageCreateInfo, #v.pStages), #v.pStages
		for i = 1, count do
			put_VkPipelineShaderStageCreateInfo(list[i - 1], v.pStages[i], held)
		end
		p.pStages = list
		p.stageCount = count
	end
	do
		local one = core.scratch(type_VkPipelineVertexInputStateCreateInfo, 1)
		put_VkPipelineVertexInputStateCreateInfo(one[0], v.pVertexInputState, held)
		p.pVertexInputState = one
	end
	do
		local one = core.scratch(type_VkPipelineInputAssemblyStateCreateInfo, 1)
		put_VkPipelineInputAssemblyStateCreateInfo(one[0], v.pInputAssemblyState, held)
		p.pInputAssemblyState = one
	end
	do
		local one = core.scratch(type_VkPipelineViewportStateCreateInfo, 1)
		put_VkPipelineViewportStateCreateInfo(one[0], v.pViewportState, held)
		p.pViewportState = one
	end
	do
		local one = core.scratch(type_VkPipelineRasterizationStateCreateInfo, 1)
		put_VkPipelineRasterizationStateCreateInfo(one[0], v.pRasterizationState, held)
		p.pRasterizationState = one
	end
	do
		local one = core.scratch(type_VkPipelineMultisampleStateCreateInfo, 1)
		put_VkPipelineMultisampleStateCreateInfo(one[0], v.pMultisampleState, held)
		p.pMultisampleState = one
	end
	if v.pDepthStencilState ~= nil then
		do
			local one = core.scratch(type_VkPipelineDepthStencilStateCreateInfo, 1)
			put_VkPipelineDepthStencilStateCreateInfo(one[0], v.pDepthStencilState, held)
			p.pDepthStencilState = one
		end
	end
	do
		local one = core.scratch(type_VkPipelineColorBlendStateCreateInfo, 1)
		put_VkPipelineColorBlendStateCreateInfo(one[0], v.pColorBlendState, held)
		p.pColorBlendState = one
	end
	do
		local one = core.scratch(type_VkPipelineDynamicStateCreateInfo, 1)
		put_VkPipelineDynamicStateCreateInfo(one[0], v.pDynamicState, held)
		p.pDynamicState = one
	end
	core.handle("VkGraphicsPipelineCreateInfo.layout", kind_VkPipelineLayout, v.layout)
	held[#held + 1] = v.layout.cell
	p.layout = v.layout.cell.pointer
	core.handle("VkGraphicsPipelineCreateInfo.renderPass", kind_VkRenderPass, v.renderPass)
	held[#held + 1] = v.renderPass.cell
	p.renderPass = v.renderPass.cell.pointer
end
local type_address = core.struct(library, "void *")
local call_vkCreateGraphicsPipelines = core.through(library, "vkCreateGraphicsPipelines", "int32_t (*)(void *, void *, uint32_t, const void *, const void *, const void *)")
local kind_VkPipeline = library.kinds.VkPipeline
local call_vkDestroyPipeline = core.through(library, "vkDestroyPipeline", "void (*)(void *, void *, const void *)")
return function(device, pCreateInfos)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkCreateGraphicsPipelines.device", kind_VkDevice, device)
	held[#held + 1] = device.cell
	a1 = device.cell.pointer
	local a2 = nil
	local a3 = #pCreateInfos
	local a4
	core.some("vkCreateGraphicsPipelines.pCreateInfos", pCreateInfos, 1, 1)
	do
		local list, count = core.scratch(type_VkGraphicsPipelineCreateInfo, #pCreateInfos), #pCreateInfos
		for i = 1, count do
			put_VkGraphicsPipelineCreateInfo(list[i - 1], pCreateInfos[i], held)
		end
		a4 = list
	end
	local a5 = nil
	local a6 = core.scratch(type_address, 1)
	local whose = core.card.whose("vkCreateGraphicsPipelines", held)
	local code = call_vkCreateGraphicsPipelines(a1, a2, a3, a4, a5, a6)
	if code < 0 then return nil, code end
	local ending = { symbol = "vkDestroyPipeline", call = function(object)
		call_vkDestroyPipeline(a1, object, nil)
	end }
	local result = core.made(kind_VkPipeline, a6[0], ending, held)
	core.card.belongs(result, whose)
	return result
end
]==],
vkCreateImage = [==[
local core, library = ...
local kind_VkDevice = library.kinds.VkDevice
local values_VkFormat = { [9] = true, [44] = true, [126] = true }
local function put_VkExtent3D(p, v, held)
	if type(v) ~= "table" then core.refuse("VkExtent3D", "a record", v) end
	core.whole("VkExtent3D.width", v.width, 1, 4294967295)
	p.width = v.width
	core.whole("VkExtent3D.height", v.height, 1, 4294967295)
	p.height = v.height
	p.depth = 1
end
local values_VkImageTiling = { [0] = true, [1000158000] = true }
local masks_VkImageUsageFlags = { 1, 2, 4, 16, 32 }
local only_those = { [0] = true }
local function put_VkExternalMemoryImageCreateInfo(p, v, held)
	p.sType = 1000072001
	p.handleTypes = 512
end
local type_VkExternalMemoryImageCreateInfo = core.struct(library, "@VkExternalMemoryImageCreateInfo")
local type_uint64t = core.struct(library, "uint64_t")
local function put_VkImageDrmFormatModifierListCreateInfoEXT(p, v, held)
	if type(v) ~= "table" then core.refuse("VkImageDrmFormatModifierListCreateInfoEXT", "a record", v) end
	p.sType = 1000158003
	core.some("VkImageDrmFormatModifierListCreateInfoEXT.pDrmFormatModifiers", v.pDrmFormatModifiers, 1, 64)
	do
		local list, count = core.scratch(type_uint64t, #v.pDrmFormatModifiers), #v.pDrmFormatModifiers
		for i = 1, count do
			if type(v.pDrmFormatModifiers[i]) ~= "table" then core.refuse("VkImageDrmFormatModifierListCreateInfoEXT.pDrmFormatModifiers", "a record", v.pDrmFormatModifiers[i]) end
			core.whole("VkImageDrmFormatModifierListCreateInfoEXT.pDrmFormatModifiers", v.pDrmFormatModifiers[i].low, 0, 4294967295)
			core.whole("VkImageDrmFormatModifierListCreateInfoEXT.pDrmFormatModifiers", v.pDrmFormatModifiers[i].high, 0, 4294967295)
			list[i - 1] = core.bits(v.pDrmFormatModifiers[i].low, v.pDrmFormatModifiers[i].high)
		end
		p.pDrmFormatModifiers = list
		p.drmFormatModifierCount = count
	end
end
local type_VkImageDrmFormatModifierListCreateInfoEXT = core.struct(library, "@VkImageDrmFormatModifierListCreateInfoEXT")
local function put_VkImageCreateInfo(p, v, held)
	if type(v) ~= "table" then core.refuse("VkImageCreateInfo", "a record", v) end
	p.sType = 14
	p.imageType = 1
	core.choice("VkImageCreateInfo.format", v.format, values_VkFormat)
	p.format = v.format
	put_VkExtent3D(p.extent, v.extent, held)
	p.mipLevels = 1
	p.arrayLayers = 1
	p.samples = 1
	core.choice("VkImageCreateInfo.tiling", v.tiling, values_VkImageTiling)
	p.tiling = v.tiling
	core.flags("VkImageCreateInfo.usage", v.usage, masks_VkImageUsageFlags, 0, only_those)
	core.right(v.usage ~= 0, "VkImageCreateInfo.usage", "it needs at least one flag")
	p.usage = v.usage
	p.sharingMode = 0
	p.initialLayout = 0
	if v.VkExternalMemoryImageCreateInfo ~= nil then
		local one = core.scratch(type_VkExternalMemoryImageCreateInfo, 1)
		put_VkExternalMemoryImageCreateInfo(one[0], v.VkExternalMemoryImageCreateInfo, held)
		one[0].pNext, p.pNext = p.pNext, one
	end
	if v.VkImageDrmFormatModifierListCreateInfoEXT ~= nil then
		local one = core.scratch(type_VkImageDrmFormatModifierListCreateInfoEXT, 1)
		put_VkImageDrmFormatModifierListCreateInfoEXT(one[0], v.VkImageDrmFormatModifierListCreateInfoEXT, held)
		one[0].pNext, p.pNext = p.pNext, one
	end
end
local type_VkImageCreateInfo = core.struct(library, "@VkImageCreateInfo")
local type_address = core.struct(library, "void *")
local call_vkCreateImage = core.through(library, "vkCreateImage", "int32_t (*)(void *, const void *, const void *, const void *)")
local kind_VkImage = library.kinds.VkImage
local call_vkDestroyImage = core.through(library, "vkDestroyImage", "void (*)(void *, void *, const void *)")
return function(device, pCreateInfo)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkCreateImage.device", kind_VkDevice, device)
	held[#held + 1] = device.cell
	a1 = device.cell.pointer
	local a2
	do
		local one = core.scratch(type_VkImageCreateInfo, 1)
		put_VkImageCreateInfo(one[0], pCreateInfo, held)
		a2 = one
	end
	local a3 = nil
	local a4 = core.scratch(type_address, 1)
	local whose = core.card.whose("vkCreateImage", held)
	local code = call_vkCreateImage(a1, a2, a3, a4)
	if code < 0 then return nil, code end
	local ending = { symbol = "vkDestroyImage", call = function(object)
		call_vkDestroyImage(a1, object, nil)
	end }
	local result = core.made(kind_VkImage, a4[0], ending, held)
	core.card.belongs(result, whose)
	return result
end
]==],
vkCreateImageView = [==[
local core, library = ...
local kind_VkDevice = library.kinds.VkDevice
local kind_VkImage = library.kinds.VkImage
local values_VkFormat = { [9] = true, [44] = true, [126] = true }
local function put_VkComponentMapping(p, v, held)

end
local masks_VkImageAspectFlags = { 1, 2 }
local only_those = { [0] = true }
local function put_VkImageSubresourceRange(p, v, held)
	if type(v) ~= "table" then core.refuse("VkImageSubresourceRange", "a record", v) end
	core.flags("VkImageSubresourceRange.aspectMask", v.aspectMask, masks_VkImageAspectFlags, 0, only_those)
	core.right(v.aspectMask ~= 0, "VkImageSubresourceRange.aspectMask", "it needs at least one flag")
	p.aspectMask = v.aspectMask
	p.levelCount = 1
	p.layerCount = 1
end
local function put_VkImageViewCreateInfo(p, v, held)
	if type(v) ~= "table" then core.refuse("VkImageViewCreateInfo", "a record", v) end
	p.sType = 15
	core.handle("VkImageViewCreateInfo.image", kind_VkImage, v.image)
	held[#held + 1] = v.image.cell
	p.image = v.image.cell.pointer
	p.viewType = 1
	core.choice("VkImageViewCreateInfo.format", v.format, values_VkFormat)
	p.format = v.format
	put_VkComponentMapping(p.components, nil, held)
	put_VkImageSubresourceRange(p.subresourceRange, v.subresourceRange, held)
end
local type_VkImageViewCreateInfo = core.struct(library, "@VkImageViewCreateInfo")
local type_address = core.struct(library, "void *")
local call_vkCreateImageView = core.through(library, "vkCreateImageView", "int32_t (*)(void *, const void *, const void *, const void *)")
local kind_VkImageView = library.kinds.VkImageView
local call_vkDestroyImageView = core.through(library, "vkDestroyImageView", "void (*)(void *, void *, const void *)")
return function(device, pCreateInfo)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkCreateImageView.device", kind_VkDevice, device)
	held[#held + 1] = device.cell
	a1 = device.cell.pointer
	local a2
	do
		local one = core.scratch(type_VkImageViewCreateInfo, 1)
		put_VkImageViewCreateInfo(one[0], pCreateInfo, held)
		a2 = one
	end
	local a3 = nil
	local a4 = core.scratch(type_address, 1)
	local whose = core.card.whose("vkCreateImageView", held)
	local code = call_vkCreateImageView(a1, a2, a3, a4)
	if code < 0 then return nil, code end
	local ending = { symbol = "vkDestroyImageView", call = function(object)
		call_vkDestroyImageView(a1, object, nil)
	end }
	local result = core.made(kind_VkImageView, a4[0], ending, held)
	core.card.belongs(result, whose)
	return result
end
]==],
vkCreateInstance = [==[
local core, library = ...
local function put_VkApplicationInfo(p, v, held)
	p.sType = 0
	p.apiVersion = 4198400
end
local type_VkApplicationInfo = core.struct(library, "@VkApplicationInfo")
local function put_VkInstanceCreateInfo(p, v, held)
	if type(v) ~= "table" then core.refuse("VkInstanceCreateInfo", "a record", v) end
	p.sType = 1
	do
		local one = core.scratch(type_VkApplicationInfo, 1)
		put_VkApplicationInfo(one[0], v.pApplicationInfo, held)
		p.pApplicationInfo = one
	end
end
local type_VkInstanceCreateInfo = core.struct(library, "@VkInstanceCreateInfo")
local type_address = core.struct(library, "void *")
local call_vkCreateInstance = core.through(library, "vkCreateInstance", "int32_t (*)(const void *, const void *, const void *)")
local kind_VkInstance = library.kinds.VkInstance
local call_vkDestroyInstance = core.through(library, "vkDestroyInstance", "void (*)(void *, const void *)")
return function(pCreateInfo)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	do
		local one = core.scratch(type_VkInstanceCreateInfo, 1)
		put_VkInstanceCreateInfo(one[0], pCreateInfo, held)
		a1 = one
	end
	local a2 = nil
	local a3 = core.scratch(type_address, 1)
	local whose = core.card.whose("vkCreateInstance", held)
	local code = call_vkCreateInstance(a1, a2, a3)
	if code < 0 then return nil, code end
	library.root = a3[0]
	local ending = { symbol = "vkDestroyInstance", call = function(object)
		call_vkDestroyInstance(object, nil)
	end }
	local result = core.made(kind_VkInstance, a3[0], ending, held)
	return result
end
]==],
vkCreatePipelineLayout = [==[
local core, library = ...
local kind_VkDevice = library.kinds.VkDevice
local type_address = core.struct(library, "void *")
local kind_VkDescriptorSetLayout = library.kinds.VkDescriptorSetLayout
local type_VkPushConstantRange = core.struct(library, "@VkPushConstantRange")
local function put_VkPushConstantRange(p, v, held)
	if type(v) ~= "table" then core.refuse("VkPushConstantRange", "a record", v) end
	p.stageFlags = 17
	core.whole("VkPushConstantRange.size", v.size, 1, 4294967295)
	p.size = v.size
end
local function put_VkPipelineLayoutCreateInfo(p, v, held)
	if type(v) ~= "table" then core.refuse("VkPipelineLayoutCreateInfo", "a record", v) end
	p.sType = 30
	core.some("VkPipelineLayoutCreateInfo.pSetLayouts", v.pSetLayouts, 1, 64)
	do
		local list, count = core.scratch(type_address, #v.pSetLayouts), #v.pSetLayouts
		for i = 1, count do
			core.handle("VkPipelineLayoutCreateInfo.pSetLayouts", kind_VkDescriptorSetLayout, v.pSetLayouts[i])
			held[#held + 1] = v.pSetLayouts[i].cell
			list[i - 1] = v.pSetLayouts[i].cell.pointer
		end
		p.pSetLayouts = list
		p.setLayoutCount = count
	end
	core.some("VkPipelineLayoutCreateInfo.pPushConstantRanges", v.pPushConstantRanges, 1, 64)
	do
		local list, count = core.scratch(type_VkPushConstantRange, #v.pPushConstantRanges), #v.pPushConstantRanges
		for i = 1, count do
			put_VkPushConstantRange(list[i - 1], v.pPushConstantRanges[i], held)
		end
		p.pPushConstantRanges = list
		p.pushConstantRangeCount = count
	end
end
local type_VkPipelineLayoutCreateInfo = core.struct(library, "@VkPipelineLayoutCreateInfo")
local call_vkCreatePipelineLayout = core.through(library, "vkCreatePipelineLayout", "int32_t (*)(void *, const void *, const void *, const void *)")
local kind_VkPipelineLayout = library.kinds.VkPipelineLayout
local call_vkDestroyPipelineLayout = core.through(library, "vkDestroyPipelineLayout", "void (*)(void *, void *, const void *)")
return function(device, pCreateInfo)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkCreatePipelineLayout.device", kind_VkDevice, device)
	held[#held + 1] = device.cell
	a1 = device.cell.pointer
	local a2
	do
		local one = core.scratch(type_VkPipelineLayoutCreateInfo, 1)
		put_VkPipelineLayoutCreateInfo(one[0], pCreateInfo, held)
		a2 = one
	end
	local a3 = nil
	local a4 = core.scratch(type_address, 1)
	local whose = core.card.whose("vkCreatePipelineLayout", held)
	local code = call_vkCreatePipelineLayout(a1, a2, a3, a4)
	if code < 0 then return nil, code end
	local ending = { symbol = "vkDestroyPipelineLayout", call = function(object)
		call_vkDestroyPipelineLayout(a1, object, nil)
	end }
	local result = core.made(kind_VkPipelineLayout, a4[0], ending, held)
	core.card.belongs(result, whose)
	return result
end
]==],
vkCreateRenderPass = [==[
local core, library = ...
local kind_VkDevice = library.kinds.VkDevice
local type_VkAttachmentDescription = core.struct(library, "@VkAttachmentDescription")
local values_VkFormat = { [9] = true, [44] = true, [126] = true }
local values_VkAttachmentLoadOp = { [0] = true, [2] = true }
local values_VkImageLayout = { [0] = true, [2] = true, [5] = true, [6] = true, [7] = true, [1] = true, [3] = true }
local function put_VkAttachmentDescription(p, v, held)
	if type(v) ~= "table" then core.refuse("VkAttachmentDescription", "a record", v) end
	core.choice("VkAttachmentDescription.format", v.format, values_VkFormat)
	p.format = v.format
	p.samples = 1
	core.choice("VkAttachmentDescription.loadOp", v.loadOp, values_VkAttachmentLoadOp)
	p.loadOp = v.loadOp
	p.storeOp = 0
	p.stencilLoadOp = 2
	p.stencilStoreOp = 1
	core.choice("VkAttachmentDescription.initialLayout", v.initialLayout, values_VkImageLayout)
	p.initialLayout = v.initialLayout
	core.choice("VkAttachmentDescription.finalLayout", v.finalLayout, values_VkImageLayout)
	p.finalLayout = v.finalLayout
end
local type_VkSubpassDescription = core.struct(library, "@VkSubpassDescription")
local type_VkAttachmentReference = core.struct(library, "@VkAttachmentReference")
local function put_VkAttachmentReference(p, v, held)
	if type(v) ~= "table" then core.refuse("VkAttachmentReference", "a record", v) end
	core.whole("VkAttachmentReference.attachment", v.attachment, 0, 4294967295)
	p.attachment = v.attachment
	core.choice("VkAttachmentReference.layout", v.layout, values_VkImageLayout)
	p.layout = v.layout
end
local function put_VkSubpassDescription(p, v, held)
	if type(v) ~= "table" then core.refuse("VkSubpassDescription", "a record", v) end
	p.pipelineBindPoint = 0
	core.some("VkSubpassDescription.pColorAttachments", v.pColorAttachments, 1, 64)
	do
		local list, count = core.scratch(type_VkAttachmentReference, #v.pColorAttachments), #v.pColorAttachments
		for i = 1, count do
			put_VkAttachmentReference(list[i - 1], v.pColorAttachments[i], held)
		end
		p.pColorAttachments = list
		p.colorAttachmentCount = count
	end
	if v.pDepthStencilAttachment ~= nil then
		do
			local one = core.scratch(type_VkAttachmentReference, 1)
			put_VkAttachmentReference(one[0], v.pDepthStencilAttachment, held)
			p.pDepthStencilAttachment = one
		end
	end
end
local function put_VkRenderPassCreateInfo(p, v, held)
	if type(v) ~= "table" then core.refuse("VkRenderPassCreateInfo", "a record", v) end
	p.sType = 38
	core.some("VkRenderPassCreateInfo.pAttachments", v.pAttachments, 1, 64)
	do
		local list, count = core.scratch(type_VkAttachmentDescription, #v.pAttachments), #v.pAttachments
		for i = 1, count do
			put_VkAttachmentDescription(list[i - 1], v.pAttachments[i], held)
		end
		p.pAttachments = list
		p.attachmentCount = count
	end
	core.some("VkRenderPassCreateInfo.pSubpasses", v.pSubpasses, 1, 64)
	do
		local list, count = core.scratch(type_VkSubpassDescription, #v.pSubpasses), #v.pSubpasses
		for i = 1, count do
			put_VkSubpassDescription(list[i - 1], v.pSubpasses[i], held)
		end
		p.pSubpasses = list
		p.subpassCount = count
	end
end
local type_VkRenderPassCreateInfo = core.struct(library, "@VkRenderPassCreateInfo")
local type_address = core.struct(library, "void *")
local call_vkCreateRenderPass = core.through(library, "vkCreateRenderPass", "int32_t (*)(void *, const void *, const void *, const void *)")
local kind_VkRenderPass = library.kinds.VkRenderPass
local call_vkDestroyRenderPass = core.through(library, "vkDestroyRenderPass", "void (*)(void *, void *, const void *)")
return function(device, pCreateInfo)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkCreateRenderPass.device", kind_VkDevice, device)
	held[#held + 1] = device.cell
	a1 = device.cell.pointer
	local a2
	do
		local one = core.scratch(type_VkRenderPassCreateInfo, 1)
		put_VkRenderPassCreateInfo(one[0], pCreateInfo, held)
		a2 = one
	end
	local a3 = nil
	local a4 = core.scratch(type_address, 1)
	local whose = core.card.whose("vkCreateRenderPass", held)
	local code = call_vkCreateRenderPass(a1, a2, a3, a4)
	if code < 0 then return nil, code end
	local ending = { symbol = "vkDestroyRenderPass", call = function(object)
		call_vkDestroyRenderPass(a1, object, nil)
	end }
	local result = core.made(kind_VkRenderPass, a4[0], ending, held)
	core.card.belongs(result, whose)
	return result
end
]==],
vkCreateSemaphore = [==[
local core, library = ...
local kind_VkDevice = library.kinds.VkDevice
local function put_VkExportSemaphoreCreateInfo(p, v, held)
	p.sType = 1000077000
	p.handleTypes = 16
end
local type_VkExportSemaphoreCreateInfo = core.struct(library, "@VkExportSemaphoreCreateInfo")
local function put_VkSemaphoreCreateInfo(p, v, held)
	if type(v) ~= "table" then core.refuse("VkSemaphoreCreateInfo", "a record", v) end
	p.sType = 9
	if v.VkExportSemaphoreCreateInfo ~= nil then
		local one = core.scratch(type_VkExportSemaphoreCreateInfo, 1)
		put_VkExportSemaphoreCreateInfo(one[0], v.VkExportSemaphoreCreateInfo, held)
		one[0].pNext, p.pNext = p.pNext, one
	end
end
local type_VkSemaphoreCreateInfo = core.struct(library, "@VkSemaphoreCreateInfo")
local type_address = core.struct(library, "void *")
local call_vkCreateSemaphore = core.through(library, "vkCreateSemaphore", "int32_t (*)(void *, const void *, const void *, const void *)")
local kind_VkSemaphore = library.kinds.VkSemaphore
local call_vkDestroySemaphore = core.through(library, "vkDestroySemaphore", "void (*)(void *, void *, const void *)")
return function(device, pCreateInfo)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkCreateSemaphore.device", kind_VkDevice, device)
	held[#held + 1] = device.cell
	a1 = device.cell.pointer
	local a2
	do
		local one = core.scratch(type_VkSemaphoreCreateInfo, 1)
		put_VkSemaphoreCreateInfo(one[0], pCreateInfo, held)
		a2 = one
	end
	local a3 = nil
	local a4 = core.scratch(type_address, 1)
	local whose = core.card.whose("vkCreateSemaphore", held)
	local code = call_vkCreateSemaphore(a1, a2, a3, a4)
	if code < 0 then return nil, code end
	local ending = { symbol = "vkDestroySemaphore", call = function(object)
		call_vkDestroySemaphore(a1, object, nil)
	end }
	local result = core.made(kind_VkSemaphore, a4[0], ending, held)
	core.card.belongs(result, whose)
	return result
end
]==],
vkCreateShaderModule = [==[
local core, library = ...
local kind_VkDevice = library.kinds.VkDevice
local function put_VkShaderModuleCreateInfo(p, v, held)
	if type(v) ~= "table" then core.refuse("VkShaderModuleCreateInfo", "a record", v) end
	p.sType = 16
	core.memory("VkShaderModuleCreateInfo.pCode", library.layouts.Bytes, v.pCode, 20)
	core.right(v.pCode:size() % 4 == 0, "VkShaderModuleCreateInfo.pCode", "its size has to be a multiple of 4 bytes")
	p.codeSize = v.pCode:size()
	p.pCode = core.scratch_bytes(v.pCode)
end
local type_VkShaderModuleCreateInfo = core.struct(library, "@VkShaderModuleCreateInfo")
local type_address = core.struct(library, "void *")
local call_vkCreateShaderModule = core.through(library, "vkCreateShaderModule", "int32_t (*)(void *, const void *, const void *, const void *)")
local kind_VkShaderModule = library.kinds.VkShaderModule
local call_vkDestroyShaderModule = core.through(library, "vkDestroyShaderModule", "void (*)(void *, void *, const void *)")
return function(device, pCreateInfo)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkCreateShaderModule.device", kind_VkDevice, device)
	held[#held + 1] = device.cell
	a1 = device.cell.pointer
	local a2
	do
		local one = core.scratch(type_VkShaderModuleCreateInfo, 1)
		put_VkShaderModuleCreateInfo(one[0], pCreateInfo, held)
		a2 = one
	end
	local a3 = nil
	local a4 = core.scratch(type_address, 1)
	local whose = core.card.whose("vkCreateShaderModule", held)
	local code = call_vkCreateShaderModule(a1, a2, a3, a4)
	if code < 0 then return nil, code end
	local ending = { symbol = "vkDestroyShaderModule", call = function(object)
		call_vkDestroyShaderModule(a1, object, nil)
	end }
	local result = core.made(kind_VkShaderModule, a4[0], ending, held)
	core.card.belongs(result, whose)
	return result
end
]==],
vkDestroyBuffer = [==[
local core, library = ...
local kind = library.kinds.VkBuffer
return function(object)
	core.handle("vkDestroyBuffer", kind, object)
	core.let_go(object)
end
]==],
vkDestroyCommandPool = [==[
local core, library = ...
local kind = library.kinds.VkCommandPool
return function(object)
	core.handle("vkDestroyCommandPool", kind, object)
	core.let_go(object)
end
]==],
vkDestroyDescriptorPool = [==[
local core, library = ...
local kind = library.kinds.VkDescriptorPool
return function(object)
	core.handle("vkDestroyDescriptorPool", kind, object)
	core.let_go(object)
end
]==],
vkDestroyDescriptorSetLayout = [==[
local core, library = ...
local kind = library.kinds.VkDescriptorSetLayout
return function(object)
	core.handle("vkDestroyDescriptorSetLayout", kind, object)
	core.let_go(object)
end
]==],
vkDestroyDevice = [==[
local core, library = ...
local kind = library.kinds.VkDevice
return function(object)
	core.handle("vkDestroyDevice", kind, object)
	core.let_go(object)
end
]==],
vkDestroyFence = [==[
local core, library = ...
local kind = library.kinds.VkFence
return function(object)
	core.handle("vkDestroyFence", kind, object)
	core.let_go(object)
end
]==],
vkDestroyFramebuffer = [==[
local core, library = ...
local kind = library.kinds.VkFramebuffer
return function(object)
	core.handle("vkDestroyFramebuffer", kind, object)
	core.let_go(object)
end
]==],
vkDestroyImage = [==[
local core, library = ...
local kind = library.kinds.VkImage
return function(object)
	core.handle("vkDestroyImage", kind, object)
	core.let_go(object)
end
]==],
vkDestroyImageView = [==[
local core, library = ...
local kind = library.kinds.VkImageView
return function(object)
	core.handle("vkDestroyImageView", kind, object)
	core.let_go(object)
end
]==],
vkDestroyInstance = [==[
local core, library = ...
local kind = library.kinds.VkInstance
return function(object)
	core.handle("vkDestroyInstance", kind, object)
	core.let_go(object)
end
]==],
vkDestroyPipeline = [==[
local core, library = ...
local kind = library.kinds.VkPipeline
return function(object)
	core.handle("vkDestroyPipeline", kind, object)
	core.let_go(object)
end
]==],
vkDestroyPipelineLayout = [==[
local core, library = ...
local kind = library.kinds.VkPipelineLayout
return function(object)
	core.handle("vkDestroyPipelineLayout", kind, object)
	core.let_go(object)
end
]==],
vkDestroyRenderPass = [==[
local core, library = ...
local kind = library.kinds.VkRenderPass
return function(object)
	core.handle("vkDestroyRenderPass", kind, object)
	core.let_go(object)
end
]==],
vkDestroySemaphore = [==[
local core, library = ...
local kind = library.kinds.VkSemaphore
return function(object)
	core.handle("vkDestroySemaphore", kind, object)
	core.let_go(object)
end
]==],
vkDestroyShaderModule = [==[
local core, library = ...
local kind = library.kinds.VkShaderModule
return function(object)
	core.handle("vkDestroyShaderModule", kind, object)
	core.let_go(object)
end
]==],
vkEndCommandBuffer = [==[
local core, library = ...
local kind_VkCommandBuffer = library.kinds.VkCommandBuffer
local call_vkEndCommandBuffer = core.through(library, "vkEndCommandBuffer", "int32_t (*)(void *)")
return function(commandBuffer)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkEndCommandBuffer.commandBuffer", kind_VkCommandBuffer, commandBuffer)
	held[#held + 1] = commandBuffer.cell
	a1 = commandBuffer.cell.pointer
	local whose = core.card.whose("vkEndCommandBuffer", held)
	local code = call_vkEndCommandBuffer(a1)
	for i = 1, #held do core.needs(commandBuffer.cell, held[i]) end
	return code
end
]==],
vkEnumerateDeviceExtensionProperties = [==[
local core, library = ...
local kind_VkPhysicalDevice = library.kinds.VkPhysicalDevice
local type_uint32t = core.struct(library, "uint32_t")
local type_VkExtensionProperties = core.struct(library, "@VkExtensionProperties")
local call_vkEnumerateDeviceExtensionProperties = core.through(library, "vkEnumerateDeviceExtensionProperties", "int32_t (*)(void *, const void *, const void *, const void *)")
local function get_VkExtensionProperties(p)
	local r = {}
	r.extensionName = core.string_at(p.extensionName)
	return r
end
return function(physicalDevice)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkEnumerateDeviceExtensionProperties.physicalDevice", kind_VkPhysicalDevice, physicalDevice)
	held[#held + 1] = physicalDevice.cell
	a1 = physicalDevice.cell.pointer
	local a2 = nil
	local a3 = core.scratch(type_uint32t, 1)
	local a4 = core.scratch(type_VkExtensionProperties, 1)
	local whose = core.card.whose("vkEnumerateDeviceExtensionProperties", held)
	a4 = nil
	local code = call_vkEnumerateDeviceExtensionProperties(a1, a2, a3, a4)
	if code < 0 then return nil, code end
	core.whole("vkEnumerateDeviceExtensionProperties.pPropertyCount", a3[0], 0, 1024)
	a4 = core.scratch(type_VkExtensionProperties, a3[0])
	code = call_vkEnumerateDeviceExtensionProperties(a1, a2, a3, a4)
	if code < 0 then return nil, code end
	local list = {}
	for i = 0, a3[0] - 1 do
		list[i + 1] = get_VkExtensionProperties(a4[i])
	end
	return list
end
]==],
vkEnumeratePhysicalDevices = [==[
local core, library = ...
local kind_VkInstance = library.kinds.VkInstance
local type_uint32t = core.struct(library, "uint32_t")
local type_address = core.struct(library, "void *")
local call_vkEnumeratePhysicalDevices = core.through(library, "vkEnumeratePhysicalDevices", "int32_t (*)(void *, const void *, const void *)")
local kind_VkPhysicalDevice = library.kinds.VkPhysicalDevice
return function(instance)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkEnumeratePhysicalDevices.instance", kind_VkInstance, instance)
	held[#held + 1] = instance.cell
	a1 = instance.cell.pointer
	local a2 = core.scratch(type_uint32t, 1)
	local a3 = core.scratch(type_address, 1)
	local whose = core.card.whose("vkEnumeratePhysicalDevices", held)
	a3 = nil
	local code = call_vkEnumeratePhysicalDevices(a1, a2, a3)
	if code < 0 then return nil, code end
	core.whole("vkEnumeratePhysicalDevices.pPhysicalDeviceCount", a2[0], 0, 1024)
	a3 = core.scratch(type_address, a2[0])
	code = call_vkEnumeratePhysicalDevices(a1, a2, a3)
	if code < 0 then return nil, code end
	local list = {}
	for i = 0, a2[0] - 1 do
		list[i + 1] = core.object(kind_VkPhysicalDevice, a3[i], nil, false, held, core.none)
	end
	return list
end
]==],
vkFreeCommandBuffers = [==[
local core, library = ...
local kind = library.kinds.VkCommandBuffer
return function(object)
	core.handle("vkFreeCommandBuffers", kind, object)
	core.let_go(object)
end
]==],
vkFreeMemory = [==[
local core, library = ...
local kind = library.kinds.VkDeviceMemory
return function(object)
	core.handle("vkFreeMemory", kind, object)
	core.let_go(object)
end
]==],
vkGetBufferMemoryRequirements = [==[
local core, library = ...
local kind_VkDevice = library.kinds.VkDevice
local kind_VkBuffer = library.kinds.VkBuffer
local type_VkMemoryRequirements = core.struct(library, "@VkMemoryRequirements")
local call_vkGetBufferMemoryRequirements = core.through(library, "vkGetBufferMemoryRequirements", "void (*)(void *, void *, const void *)")
local function get_VkMemoryRequirements(p)
	local r = {}
	r.size = tonumber(p.size)
	r.alignment = tonumber(p.alignment)
	r.memoryTypeBits = tonumber(p.memoryTypeBits)
	return r
end
return function(device, buffer)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkGetBufferMemoryRequirements.device", kind_VkDevice, device)
	held[#held + 1] = device.cell
	a1 = device.cell.pointer
	local a2
	core.handle("vkGetBufferMemoryRequirements.buffer", kind_VkBuffer, buffer)
	held[#held + 1] = buffer.cell
	a2 = buffer.cell.pointer
	local a3 = core.scratch(type_VkMemoryRequirements, 1)
	local whose = core.card.whose("vkGetBufferMemoryRequirements", held)
	call_vkGetBufferMemoryRequirements(a1, a2, a3)
	local result = get_VkMemoryRequirements(a3[0])
	return result
end
]==],
vkGetDeviceQueue = [==[
local core, library = ...
local kind_VkDevice = library.kinds.VkDevice
local type_address = core.struct(library, "void *")
local call_vkGetDeviceQueue = core.through(library, "vkGetDeviceQueue", "void (*)(void *, uint32_t, uint32_t, const void *)")
local kind_VkQueue = library.kinds.VkQueue
return function(device, queueFamilyIndex)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkGetDeviceQueue.device", kind_VkDevice, device)
	held[#held + 1] = device.cell
	a1 = device.cell.pointer
	local a2
	core.whole("vkGetDeviceQueue.queueFamilyIndex", queueFamilyIndex, 0, 4294967295)
	a2 = queueFamilyIndex
	local a3 = 0
	local a4 = core.scratch(type_address, 1)
	local whose = core.card.whose("vkGetDeviceQueue", held)
	call_vkGetDeviceQueue(a1, a2, a3, a4)
	return core.card.belongs(core.object(kind_VkQueue, a4[0], nil, false, held, core.none), whose)
end
]==],
vkGetImageDrmFormatModifierPropertiesEXT = [==[
local core, library = ...
local kind_VkDevice = library.kinds.VkDevice
local kind_VkImage = library.kinds.VkImage
local type_VkImageDrmFormatModifierPropertiesEXT = core.struct(library, "@VkImageDrmFormatModifierPropertiesEXT")
local call_vkGetImageDrmFormatModifierPropertiesEXT = core.through(library, "vkGetImageDrmFormatModifierPropertiesEXT", "int32_t (*)(void *, void *, const void *)")
local function get_VkImageDrmFormatModifierPropertiesEXT(p)
	local r = {}
	r.drmFormatModifier = { low = core.low(p.drmFormatModifier), high = core.high(p.drmFormatModifier) }
	return r
end
return function(device, image)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkGetImageDrmFormatModifierPropertiesEXT.device", kind_VkDevice, device)
	held[#held + 1] = device.cell
	a1 = device.cell.pointer
	local a2
	core.handle("vkGetImageDrmFormatModifierPropertiesEXT.image", kind_VkImage, image)
	held[#held + 1] = image.cell
	a2 = image.cell.pointer
	local a3 = core.scratch(type_VkImageDrmFormatModifierPropertiesEXT, 1)
	local whose = core.card.whose("vkGetImageDrmFormatModifierPropertiesEXT", held)
	a3[0].sType = 1000158005
	local code = call_vkGetImageDrmFormatModifierPropertiesEXT(a1, a2, a3)
	if code < 0 then return nil, code end
	local result = get_VkImageDrmFormatModifierPropertiesEXT(a3[0])
	return result
end
]==],
vkGetImageMemoryRequirements = [==[
local core, library = ...
local kind_VkDevice = library.kinds.VkDevice
local kind_VkImage = library.kinds.VkImage
local type_VkMemoryRequirements = core.struct(library, "@VkMemoryRequirements")
local call_vkGetImageMemoryRequirements = core.through(library, "vkGetImageMemoryRequirements", "void (*)(void *, void *, const void *)")
local function get_VkMemoryRequirements(p)
	local r = {}
	r.size = tonumber(p.size)
	r.alignment = tonumber(p.alignment)
	r.memoryTypeBits = tonumber(p.memoryTypeBits)
	return r
end
return function(device, image)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkGetImageMemoryRequirements.device", kind_VkDevice, device)
	held[#held + 1] = device.cell
	a1 = device.cell.pointer
	local a2
	core.handle("vkGetImageMemoryRequirements.image", kind_VkImage, image)
	held[#held + 1] = image.cell
	a2 = image.cell.pointer
	local a3 = core.scratch(type_VkMemoryRequirements, 1)
	local whose = core.card.whose("vkGetImageMemoryRequirements", held)
	call_vkGetImageMemoryRequirements(a1, a2, a3)
	local result = get_VkMemoryRequirements(a3[0])
	return result
end
]==],
vkGetImageSubresourceLayout = [==[
local core, library = ...
local kind_VkDevice = library.kinds.VkDevice
local kind_VkImage = library.kinds.VkImage
local function put_VkImageSubresource(p, v, held)
	p.aspectMask = 128
end
local type_VkImageSubresource = core.struct(library, "@VkImageSubresource")
local type_VkSubresourceLayout = core.struct(library, "@VkSubresourceLayout")
local call_vkGetImageSubresourceLayout = core.through(library, "vkGetImageSubresourceLayout", "void (*)(void *, void *, const void *, const void *)")
local function get_VkSubresourceLayout(p)
	local r = {}
	r.offset = tonumber(p.offset)
	r.rowPitch = tonumber(p.rowPitch)
	return r
end
return function(device, image, pSubresource)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkGetImageSubresourceLayout.device", kind_VkDevice, device)
	held[#held + 1] = device.cell
	a1 = device.cell.pointer
	local a2
	core.handle("vkGetImageSubresourceLayout.image", kind_VkImage, image)
	held[#held + 1] = image.cell
	a2 = image.cell.pointer
	local a3
	do
		local one = core.scratch(type_VkImageSubresource, 1)
		put_VkImageSubresource(one[0], pSubresource, held)
		a3 = one
	end
	local a4 = core.scratch(type_VkSubresourceLayout, 1)
	local whose = core.card.whose("vkGetImageSubresourceLayout", held)
	call_vkGetImageSubresourceLayout(a1, a2, a3, a4)
	local result = get_VkSubresourceLayout(a4[0])
	return result
end
]==],
vkGetMemoryFdKHR = [==[
local core, library = ...
local kind_VkDevice = library.kinds.VkDevice
local kind_VkDeviceMemory = library.kinds.VkDeviceMemory
local function put_VkMemoryGetFdInfoKHR(p, v, held)
	if type(v) ~= "table" then core.refuse("VkMemoryGetFdInfoKHR", "a record", v) end
	p.sType = 1000074002
	core.handle("VkMemoryGetFdInfoKHR.memory", kind_VkDeviceMemory, v.memory)
	held[#held + 1] = v.memory.cell
	p.memory = v.memory.cell.pointer
	p.handleType = 512
end
local type_VkMemoryGetFdInfoKHR = core.struct(library, "@VkMemoryGetFdInfoKHR")
local type_int32t = core.struct(library, "int32_t")
local call_vkGetMemoryFdKHR = core.through(library, "vkGetMemoryFdKHR", "int32_t (*)(void *, const void *, const void *)")
return function(device, pGetFdInfo)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkGetMemoryFdKHR.device", kind_VkDevice, device)
	held[#held + 1] = device.cell
	a1 = device.cell.pointer
	local a2
	do
		local one = core.scratch(type_VkMemoryGetFdInfoKHR, 1)
		put_VkMemoryGetFdInfoKHR(one[0], pGetFdInfo, held)
		a2 = one
	end
	local a3 = core.scratch(type_int32t, 1)
	local whose = core.card.whose("vkGetMemoryFdKHR", held)
	local code = call_vkGetMemoryFdKHR(a1, a2, a3)
	if code < 0 then return nil, code end
	return a3[0]
end
]==],
vkGetPhysicalDeviceExternalSemaphoreProperties = [==[
local core, library = ...
local kind_VkPhysicalDevice = library.kinds.VkPhysicalDevice
local function put_VkPhysicalDeviceExternalSemaphoreInfo(p, v, held)
	p.sType = 1000076000
	p.handleType = 16
end
local type_VkPhysicalDeviceExternalSemaphoreInfo = core.struct(library, "@VkPhysicalDeviceExternalSemaphoreInfo")
local type_VkExternalSemaphoreProperties = core.struct(library, "@VkExternalSemaphoreProperties")
local call_vkGetPhysicalDeviceExternalSemaphoreProperties = core.through(library, "vkGetPhysicalDeviceExternalSemaphoreProperties", "void (*)(void *, const void *, const void *)")
local function get_VkExternalSemaphoreProperties(p)
	local r = {}
	r.externalSemaphoreFeatures = tonumber(p.externalSemaphoreFeatures)
	return r
end
return function(physicalDevice, pExternalSemaphoreInfo)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkGetPhysicalDeviceExternalSemaphoreProperties.physicalDevice", kind_VkPhysicalDevice, physicalDevice)
	held[#held + 1] = physicalDevice.cell
	a1 = physicalDevice.cell.pointer
	local a2
	do
		local one = core.scratch(type_VkPhysicalDeviceExternalSemaphoreInfo, 1)
		put_VkPhysicalDeviceExternalSemaphoreInfo(one[0], pExternalSemaphoreInfo, held)
		a2 = one
	end
	local a3 = core.scratch(type_VkExternalSemaphoreProperties, 1)
	local whose = core.card.whose("vkGetPhysicalDeviceExternalSemaphoreProperties", held)
	a3[0].sType = 1000076001
	call_vkGetPhysicalDeviceExternalSemaphoreProperties(a1, a2, a3)
	local result = get_VkExternalSemaphoreProperties(a3[0])
	return result
end
]==],
vkGetPhysicalDeviceFormatProperties = [==[
local core, library = ...
local kind_VkPhysicalDevice = library.kinds.VkPhysicalDevice
local values_VkFormat = { [9] = true, [44] = true, [126] = true }
local type_VkFormatProperties = core.struct(library, "@VkFormatProperties")
local call_vkGetPhysicalDeviceFormatProperties = core.through(library, "vkGetPhysicalDeviceFormatProperties", "void (*)(void *, int32_t, const void *)")
local function get_VkFormatProperties(p)
	local r = {}
	r.optimalTilingFeatures = tonumber(p.optimalTilingFeatures)
	return r
end
return function(physicalDevice, format)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkGetPhysicalDeviceFormatProperties.physicalDevice", kind_VkPhysicalDevice, physicalDevice)
	held[#held + 1] = physicalDevice.cell
	a1 = physicalDevice.cell.pointer
	local a2
	core.choice("vkGetPhysicalDeviceFormatProperties.format", format, values_VkFormat)
	a2 = format
	local a3 = core.scratch(type_VkFormatProperties, 1)
	local whose = core.card.whose("vkGetPhysicalDeviceFormatProperties", held)
	call_vkGetPhysicalDeviceFormatProperties(a1, a2, a3)
	local result = get_VkFormatProperties(a3[0])
	return result
end
]==],
vkGetPhysicalDeviceFormatProperties2 = [==[
local core, library = ...
local kind_VkPhysicalDevice = library.kinds.VkPhysicalDevice
local values_VkFormat = { [9] = true, [44] = true, [126] = true }
local type_VkFormatProperties2 = core.struct(library, "@VkFormatProperties2")
local call_vkGetPhysicalDeviceFormatProperties2 = core.through(library, "vkGetPhysicalDeviceFormatProperties2", "void (*)(void *, int32_t, const void *)")
local function get_VkDrmFormatModifierPropertiesEXT(p)
	local r = {}
	r.drmFormatModifier = { low = core.low(p.drmFormatModifier), high = core.high(p.drmFormatModifier) }
	r.drmFormatModifierPlaneCount = tonumber(p.drmFormatModifierPlaneCount)
	r.drmFormatModifierTilingFeatures = tonumber(p.drmFormatModifierTilingFeatures)
	return r
end
local type_VkDrmFormatModifierPropertiesEXT = core.struct(library, "@VkDrmFormatModifierPropertiesEXT")
local function get_VkDrmFormatModifierPropertiesListEXT(p)
	local r = {}
	r.pDrmFormatModifierProperties = {}
	for i = 0, p.drmFormatModifierCount - 1 do r.pDrmFormatModifierProperties[i + 1] = get_VkDrmFormatModifierPropertiesEXT(core.structs(type_VkDrmFormatModifierPropertiesEXT, p.pDrmFormatModifierProperties)[i]) end
	return r
end
local type_VkDrmFormatModifierPropertiesListEXT = core.struct(library, "@VkDrmFormatModifierPropertiesListEXT")
local function get_VkFormatProperties2(p)
	local r = {}
	
	return r
end
return function(physicalDevice, format)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkGetPhysicalDeviceFormatProperties2.physicalDevice", kind_VkPhysicalDevice, physicalDevice)
	held[#held + 1] = physicalDevice.cell
	a1 = physicalDevice.cell.pointer
	local a2
	core.choice("vkGetPhysicalDeviceFormatProperties2.format", format, values_VkFormat)
	a2 = format
	local a3 = core.scratch(type_VkFormatProperties2, 1)
	local whose = core.card.whose("vkGetPhysicalDeviceFormatProperties2", held)
	a3[0].sType = 1000059002
	local next1 = core.scratch(type_VkDrmFormatModifierPropertiesListEXT, 1)
	next1[0].sType = 1000158000
	next1[0].pNext, a3[0].pNext = a3[0].pNext, next1
	call_vkGetPhysicalDeviceFormatProperties2(a1, a2, a3)
	core.whole("VkDrmFormatModifierPropertiesListEXT.drmFormatModifierCount", next1[0].drmFormatModifierCount, 0, 1024)
	next1[0].pDrmFormatModifierProperties = core.scratch(type_VkDrmFormatModifierPropertiesEXT, next1[0].drmFormatModifierCount)
	call_vkGetPhysicalDeviceFormatProperties2(a1, a2, a3)
	local result = get_VkFormatProperties2(a3[0])
	result.VkDrmFormatModifierPropertiesListEXT = get_VkDrmFormatModifierPropertiesListEXT(next1[0])
	return result
end
]==],
vkGetPhysicalDeviceImageFormatProperties = [==[
local core, library = ...
local kind_VkPhysicalDevice = library.kinds.VkPhysicalDevice
local values_VkFormat = { [9] = true, [44] = true, [126] = true }
local masks_VkImageUsageFlags = { 1, 2, 4, 16, 32 }
local only_those = { [0] = true }
local type_VkImageFormatProperties = core.struct(library, "@VkImageFormatProperties")
local call_vkGetPhysicalDeviceImageFormatProperties = core.through(library, "vkGetPhysicalDeviceImageFormatProperties", "int32_t (*)(void *, int32_t, int32_t, int32_t, uint32_t, uint32_t, const void *)")
local function get_VkExtent3D(p)
	local r = {}
	r.width = tonumber(p.width)
	r.height = tonumber(p.height)
	return r
end
local function get_VkImageFormatProperties(p)
	local r = {}
	r.maxExtent = get_VkExtent3D(p.maxExtent)
	return r
end
return function(physicalDevice, format, usage)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkGetPhysicalDeviceImageFormatProperties.physicalDevice", kind_VkPhysicalDevice, physicalDevice)
	held[#held + 1] = physicalDevice.cell
	a1 = physicalDevice.cell.pointer
	local a2
	core.choice("vkGetPhysicalDeviceImageFormatProperties.format", format, values_VkFormat)
	a2 = format
	local a3 = 1
	local a4 = 0
	local a5
	core.flags("vkGetPhysicalDeviceImageFormatProperties.usage", usage, masks_VkImageUsageFlags, 0, only_those)
	core.right(usage ~= 0, "vkGetPhysicalDeviceImageFormatProperties.usage", "it needs at least one flag")
	a5 = usage
	local a6 = 0
	local a7 = core.scratch(type_VkImageFormatProperties, 1)
	local whose = core.card.whose("vkGetPhysicalDeviceImageFormatProperties", held)
	local code = call_vkGetPhysicalDeviceImageFormatProperties(a1, a2, a3, a4, a5, a6, a7)
	if code < 0 then return nil, code end
	local result = get_VkImageFormatProperties(a7[0])
	return result
end
]==],
vkGetPhysicalDeviceImageFormatProperties2 = [==[
local core, library = ...
local kind_VkPhysicalDevice = library.kinds.VkPhysicalDevice
local values_VkFormat = { [9] = true, [44] = true, [126] = true }
local masks_VkImageUsageFlags = { 1, 2, 4, 16, 32 }
local only_those = { [0] = true }
local function put_VkPhysicalDeviceExternalImageFormatInfo(p, v, held)
	p.sType = 1000071000
	p.handleType = 512
end
local type_VkPhysicalDeviceExternalImageFormatInfo = core.struct(library, "@VkPhysicalDeviceExternalImageFormatInfo")
local function put_VkPhysicalDeviceImageDrmFormatModifierInfoEXT(p, v, held)
	if type(v) ~= "table" then core.refuse("VkPhysicalDeviceImageDrmFormatModifierInfoEXT", "a record", v) end
	p.sType = 1000158002
	if type(v.drmFormatModifier) ~= "table" then core.refuse("VkPhysicalDeviceImageDrmFormatModifierInfoEXT.drmFormatModifier", "a record", v.drmFormatModifier) end
	core.whole("VkPhysicalDeviceImageDrmFormatModifierInfoEXT.drmFormatModifier", v.drmFormatModifier.low, 0, 4294967295)
	core.whole("VkPhysicalDeviceImageDrmFormatModifierInfoEXT.drmFormatModifier", v.drmFormatModifier.high, 0, 4294967295)
	p.drmFormatModifier = core.bits(v.drmFormatModifier.low, v.drmFormatModifier.high)
	p.sharingMode = 0
end
local type_VkPhysicalDeviceImageDrmFormatModifierInfoEXT = core.struct(library, "@VkPhysicalDeviceImageDrmFormatModifierInfoEXT")
local function put_VkPhysicalDeviceImageFormatInfo2(p, v, held)
	if type(v) ~= "table" then core.refuse("VkPhysicalDeviceImageFormatInfo2", "a record", v) end
	p.sType = 1000059004
	core.choice("VkPhysicalDeviceImageFormatInfo2.format", v.format, values_VkFormat)
	p.format = v.format
	p.type = 1
	p.tiling = 1000158000
	core.flags("VkPhysicalDeviceImageFormatInfo2.usage", v.usage, masks_VkImageUsageFlags, 0, only_those)
	core.right(v.usage ~= 0, "VkPhysicalDeviceImageFormatInfo2.usage", "it needs at least one flag")
	p.usage = v.usage
	if v.VkPhysicalDeviceExternalImageFormatInfo ~= nil then
		local one = core.scratch(type_VkPhysicalDeviceExternalImageFormatInfo, 1)
		put_VkPhysicalDeviceExternalImageFormatInfo(one[0], v.VkPhysicalDeviceExternalImageFormatInfo, held)
		one[0].pNext, p.pNext = p.pNext, one
	end
	if v.VkPhysicalDeviceImageDrmFormatModifierInfoEXT ~= nil then
		local one = core.scratch(type_VkPhysicalDeviceImageDrmFormatModifierInfoEXT, 1)
		put_VkPhysicalDeviceImageDrmFormatModifierInfoEXT(one[0], v.VkPhysicalDeviceImageDrmFormatModifierInfoEXT, held)
		one[0].pNext, p.pNext = p.pNext, one
	end
end
local type_VkPhysicalDeviceImageFormatInfo2 = core.struct(library, "@VkPhysicalDeviceImageFormatInfo2")
local type_VkImageFormatProperties2 = core.struct(library, "@VkImageFormatProperties2")
local call_vkGetPhysicalDeviceImageFormatProperties2 = core.through(library, "vkGetPhysicalDeviceImageFormatProperties2", "int32_t (*)(void *, const void *, const void *)")
local function get_VkExternalMemoryProperties(p)
	local r = {}
	r.externalMemoryFeatures = tonumber(p.externalMemoryFeatures)
	return r
end
local function get_VkExternalImageFormatProperties(p)
	local r = {}
	r.externalMemoryProperties = get_VkExternalMemoryProperties(p.externalMemoryProperties)
	return r
end
local type_VkExternalImageFormatProperties = core.struct(library, "@VkExternalImageFormatProperties")
local function get_VkExtent3D(p)
	local r = {}
	r.width = tonumber(p.width)
	r.height = tonumber(p.height)
	return r
end
local function get_VkImageFormatProperties(p)
	local r = {}
	r.maxExtent = get_VkExtent3D(p.maxExtent)
	return r
end
local function get_VkImageFormatProperties2(p)
	local r = {}
	r.imageFormatProperties = get_VkImageFormatProperties(p.imageFormatProperties)
	return r
end
return function(physicalDevice, pImageFormatInfo)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkGetPhysicalDeviceImageFormatProperties2.physicalDevice", kind_VkPhysicalDevice, physicalDevice)
	held[#held + 1] = physicalDevice.cell
	a1 = physicalDevice.cell.pointer
	local a2
	do
		local one = core.scratch(type_VkPhysicalDeviceImageFormatInfo2, 1)
		put_VkPhysicalDeviceImageFormatInfo2(one[0], pImageFormatInfo, held)
		a2 = one
	end
	local a3 = core.scratch(type_VkImageFormatProperties2, 1)
	local whose = core.card.whose("vkGetPhysicalDeviceImageFormatProperties2", held)
	a3[0].sType = 1000059003
	local next1 = core.scratch(type_VkExternalImageFormatProperties, 1)
	next1[0].sType = 1000071001
	next1[0].pNext, a3[0].pNext = a3[0].pNext, next1
	local code = call_vkGetPhysicalDeviceImageFormatProperties2(a1, a2, a3)
	if code < 0 then return nil, code end
	local result = get_VkImageFormatProperties2(a3[0])
	result.VkExternalImageFormatProperties = get_VkExternalImageFormatProperties(next1[0])
	return result
end
]==],
vkGetPhysicalDeviceMemoryProperties = [==[
local core, library = ...
local kind_VkPhysicalDevice = library.kinds.VkPhysicalDevice
local type_VkPhysicalDeviceMemoryProperties = core.struct(library, "@VkPhysicalDeviceMemoryProperties")
local call_vkGetPhysicalDeviceMemoryProperties = core.through(library, "vkGetPhysicalDeviceMemoryProperties", "void (*)(void *, const void *)")
local function get_VkMemoryType(p)
	local r = {}
	r.propertyFlags = tonumber(p.propertyFlags)
	r.heapIndex = tonumber(p.heapIndex)
	return r
end
local function get_VkMemoryHeap(p)
	local r = {}
	r.size = tonumber(p.size)
	return r
end
local function get_VkPhysicalDeviceMemoryProperties(p)
	local r = {}
	r.memoryTypes = {}
	for i = 0, math.min(32, p.memoryTypeCount) - 1 do r.memoryTypes[i + 1] = get_VkMemoryType(p.memoryTypes[i]) end
	r.memoryHeaps = {}
	for i = 0, math.min(16, p.memoryHeapCount) - 1 do r.memoryHeaps[i + 1] = get_VkMemoryHeap(p.memoryHeaps[i]) end
	return r
end
return function(physicalDevice)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkGetPhysicalDeviceMemoryProperties.physicalDevice", kind_VkPhysicalDevice, physicalDevice)
	held[#held + 1] = physicalDevice.cell
	a1 = physicalDevice.cell.pointer
	local a2 = core.scratch(type_VkPhysicalDeviceMemoryProperties, 1)
	local whose = core.card.whose("vkGetPhysicalDeviceMemoryProperties", held)
	call_vkGetPhysicalDeviceMemoryProperties(a1, a2)
	local result = get_VkPhysicalDeviceMemoryProperties(a2[0])
	return result
end
]==],
vkGetPhysicalDeviceProperties = [==[
local core, library = ...
local kind_VkPhysicalDevice = library.kinds.VkPhysicalDevice
local type_VkPhysicalDeviceProperties = core.struct(library, "@VkPhysicalDeviceProperties")
local call_vkGetPhysicalDeviceProperties = core.through(library, "vkGetPhysicalDeviceProperties", "void (*)(void *, const void *)")
local function get_VkPhysicalDeviceLimits(p)
	local r = {}
	r.maxImageDimension2D = tonumber(p.maxImageDimension2D)
	r.maxStorageBufferRange = tonumber(p.maxStorageBufferRange)
	r.maxMemoryAllocationCount = tonumber(p.maxMemoryAllocationCount)
	r.maxFramebufferWidth = tonumber(p.maxFramebufferWidth)
	r.maxFramebufferHeight = tonumber(p.maxFramebufferHeight)
	return r
end
local function get_VkPhysicalDeviceProperties(p)
	local r = {}
	r.apiVersion = tonumber(p.apiVersion)
	r.driverVersion = tonumber(p.driverVersion)
	r.vendorID = tonumber(p.vendorID)
	r.deviceID = tonumber(p.deviceID)
	r.deviceType = tonumber(p.deviceType)
	r.deviceName = core.string_at(p.deviceName)
	r.limits = get_VkPhysicalDeviceLimits(p.limits)
	return r
end
return function(physicalDevice)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkGetPhysicalDeviceProperties.physicalDevice", kind_VkPhysicalDevice, physicalDevice)
	held[#held + 1] = physicalDevice.cell
	a1 = physicalDevice.cell.pointer
	local a2 = core.scratch(type_VkPhysicalDeviceProperties, 1)
	local whose = core.card.whose("vkGetPhysicalDeviceProperties", held)
	call_vkGetPhysicalDeviceProperties(a1, a2)
	local result = get_VkPhysicalDeviceProperties(a2[0])
	return result
end
]==],
vkGetPhysicalDeviceProperties2 = [==[
local core, library = ...
local kind_VkPhysicalDevice = library.kinds.VkPhysicalDevice
local type_VkPhysicalDeviceProperties2 = core.struct(library, "@VkPhysicalDeviceProperties2")
local call_vkGetPhysicalDeviceProperties2 = core.through(library, "vkGetPhysicalDeviceProperties2", "void (*)(void *, const void *)")
local function get_VkPhysicalDeviceDrmPropertiesEXT(p)
	local r = {}
	r.hasPrimary = p.hasPrimary ~= 0
	r.hasRender = p.hasRender ~= 0
	r.primaryMajor = tonumber(p.primaryMajor)
	r.primaryMinor = tonumber(p.primaryMinor)
	r.renderMajor = tonumber(p.renderMajor)
	r.renderMinor = tonumber(p.renderMinor)
	return r
end
local type_VkPhysicalDeviceDrmPropertiesEXT = core.struct(library, "@VkPhysicalDeviceDrmPropertiesEXT")
local function get_VkPhysicalDeviceProperties2(p)
	local r = {}
	
	return r
end
return function(physicalDevice)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkGetPhysicalDeviceProperties2.physicalDevice", kind_VkPhysicalDevice, physicalDevice)
	held[#held + 1] = physicalDevice.cell
	a1 = physicalDevice.cell.pointer
	local a2 = core.scratch(type_VkPhysicalDeviceProperties2, 1)
	local whose = core.card.whose("vkGetPhysicalDeviceProperties2", held)
	a2[0].sType = 1000059001
	local next1 = core.scratch(type_VkPhysicalDeviceDrmPropertiesEXT, 1)
	next1[0].sType = 1000353000
	next1[0].pNext, a2[0].pNext = a2[0].pNext, next1
	call_vkGetPhysicalDeviceProperties2(a1, a2)
	local result = get_VkPhysicalDeviceProperties2(a2[0])
	result.VkPhysicalDeviceDrmPropertiesEXT = get_VkPhysicalDeviceDrmPropertiesEXT(next1[0])
	return result
end
]==],
vkGetPhysicalDeviceQueueFamilyProperties = [==[
local core, library = ...
local kind_VkPhysicalDevice = library.kinds.VkPhysicalDevice
local type_uint32t = core.struct(library, "uint32_t")
local type_VkQueueFamilyProperties = core.struct(library, "@VkQueueFamilyProperties")
local call_vkGetPhysicalDeviceQueueFamilyProperties = core.through(library, "vkGetPhysicalDeviceQueueFamilyProperties", "void (*)(void *, const void *, const void *)")
local function get_VkQueueFamilyProperties(p)
	local r = {}
	r.queueFlags = tonumber(p.queueFlags)
	r.queueCount = tonumber(p.queueCount)
	return r
end
return function(physicalDevice)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkGetPhysicalDeviceQueueFamilyProperties.physicalDevice", kind_VkPhysicalDevice, physicalDevice)
	held[#held + 1] = physicalDevice.cell
	a1 = physicalDevice.cell.pointer
	local a2 = core.scratch(type_uint32t, 1)
	local a3 = core.scratch(type_VkQueueFamilyProperties, 1)
	local whose = core.card.whose("vkGetPhysicalDeviceQueueFamilyProperties", held)
	a3 = nil
	call_vkGetPhysicalDeviceQueueFamilyProperties(a1, a2, a3)
	core.whole("vkGetPhysicalDeviceQueueFamilyProperties.pQueueFamilyPropertyCount", a2[0], 0, 1024)
	a3 = core.scratch(type_VkQueueFamilyProperties, a2[0])
	call_vkGetPhysicalDeviceQueueFamilyProperties(a1, a2, a3)
	local list = {}
	for i = 0, a2[0] - 1 do
		list[i + 1] = get_VkQueueFamilyProperties(a3[i])
	end
	return list
end
]==],
vkGetSemaphoreFdKHR = [==[
local core, library = ...
local kind_VkDevice = library.kinds.VkDevice
local kind_VkSemaphore = library.kinds.VkSemaphore
local function put_VkSemaphoreGetFdInfoKHR(p, v, held)
	if type(v) ~= "table" then core.refuse("VkSemaphoreGetFdInfoKHR", "a record", v) end
	p.sType = 1000079001
	core.handle("VkSemaphoreGetFdInfoKHR.semaphore", kind_VkSemaphore, v.semaphore)
	held[#held + 1] = v.semaphore.cell
	p.semaphore = v.semaphore.cell.pointer
	p.handleType = 16
end
local type_VkSemaphoreGetFdInfoKHR = core.struct(library, "@VkSemaphoreGetFdInfoKHR")
local type_int32t = core.struct(library, "int32_t")
local call_vkGetSemaphoreFdKHR = core.through(library, "vkGetSemaphoreFdKHR", "int32_t (*)(void *, const void *, const void *)")
return function(device, pGetFdInfo)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkGetSemaphoreFdKHR.device", kind_VkDevice, device)
	held[#held + 1] = device.cell
	a1 = device.cell.pointer
	local a2
	do
		local one = core.scratch(type_VkSemaphoreGetFdInfoKHR, 1)
		put_VkSemaphoreGetFdInfoKHR(one[0], pGetFdInfo, held)
		a2 = one
	end
	local a3 = core.scratch(type_int32t, 1)
	local whose = core.card.whose("vkGetSemaphoreFdKHR", held)
	core.right(core.card.pending[pGetFdInfo.semaphore.cell], "vkGetSemaphoreFdKHR.semaphore", "no order signals it")
	core.card.pending[pGetFdInfo.semaphore.cell] = false
	local code = call_vkGetSemaphoreFdKHR(a1, a2, a3)
	if code < 0 then return nil, code end
	return a3[0]
end
]==],
vkMapMemory = [==[
local core, library = ...
local kind_VkDevice = library.kinds.VkDevice
local kind_VkDeviceMemory = library.kinds.VkDeviceMemory
local type_address = core.struct(library, "void *")
local call_vkMapMemory = core.through(library, "vkMapMemory", "int32_t (*)(void *, void *, uint64_t, uint64_t, uint32_t, const void *)")
return function(device, memory, size)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkMapMemory.device", kind_VkDevice, device)
	held[#held + 1] = device.cell
	a1 = device.cell.pointer
	local a2
	core.handle("vkMapMemory.memory", kind_VkDeviceMemory, memory)
	held[#held + 1] = memory.cell
	a2 = memory.cell.pointer
	local a3 = 0
	local a4
	core.whole("vkMapMemory.size", size, 1, 9007199254740991)
	a4 = size
	local a5 = 0
	local a6 = core.scratch(type_address, 1)
	local whose = core.card.whose("vkMapMemory", held)
	core.right(size == core.card.sizes[memory.cell], "vkMapMemory.size", "all of the memory has to be mapped, and only once")
	local code = call_vkMapMemory(a1, a2, a3, a4, a5, a6)
	if code < 0 then return nil, code end
	core.card.sizes[memory.cell] = nil
	return core.mapping(library.layouts.Bytes, a6[0], size, memory.cell)
end
]==],
vkQueueSubmit = [==[
local core, library = ...
local kind_VkQueue = library.kinds.VkQueue
local type_VkSubmitInfo = core.struct(library, "@VkSubmitInfo")
local type_address = core.struct(library, "void *")
local kind_VkCommandBuffer = library.kinds.VkCommandBuffer
local kind_VkSemaphore = library.kinds.VkSemaphore
local function put_VkSubmitInfo(p, v, held)
	if type(v) ~= "table" then core.refuse("VkSubmitInfo", "a record", v) end
	p.sType = 4
	core.some("VkSubmitInfo.pCommandBuffers", v.pCommandBuffers, 1, 64)
	do
		local list, count = core.scratch(type_address, #v.pCommandBuffers), #v.pCommandBuffers
		for i = 1, count do
			core.handle("VkSubmitInfo.pCommandBuffers", kind_VkCommandBuffer, v.pCommandBuffers[i])
			held[#held + 1] = v.pCommandBuffers[i].cell
			list[i - 1] = v.pCommandBuffers[i].cell.pointer
		end
		p.pCommandBuffers = list
		p.commandBufferCount = count
	end
	if v.pSignalSemaphores ~= nil then
		core.some("VkSubmitInfo.pSignalSemaphores", v.pSignalSemaphores, 1, 64)
		do
			local list, count = core.scratch(type_address, #v.pSignalSemaphores), #v.pSignalSemaphores
			for i = 1, count do
				core.handle("VkSubmitInfo.pSignalSemaphores", kind_VkSemaphore, v.pSignalSemaphores[i])
				held[#held + 1] = v.pSignalSemaphores[i].cell
				list[i - 1] = v.pSignalSemaphores[i].cell.pointer
			end
			p.pSignalSemaphores = list
			p.signalSemaphoreCount = count
		end
	end
end
local kind_VkFence = library.kinds.VkFence
local call_vkQueueSubmit = core.through(library, "vkQueueSubmit", "int32_t (*)(void *, uint32_t, const void *, void *)")
return function(queue, pSubmits, fence)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkQueueSubmit.queue", kind_VkQueue, queue)
	held[#held + 1] = queue.cell
	a1 = queue.cell.pointer
	local a2 = #pSubmits
	local a3
	core.some("vkQueueSubmit.pSubmits", pSubmits, 1, 1)
	do
		local list, count = core.scratch(type_VkSubmitInfo, #pSubmits), #pSubmits
		for i = 1, count do
			put_VkSubmitInfo(list[i - 1], pSubmits[i], held)
		end
		a3 = list
	end
	local a4
	core.handle("vkQueueSubmit.fence", kind_VkFence, fence)
	held[#held + 1] = fence.cell
	a4 = fence.cell.pointer
	local whose = core.card.whose("vkQueueSubmit", held)
	core.right(not core.card.pending[fence.cell], "vkQueueSubmit.fence", "it was used before")
	for _, one in ipairs(pSubmits[1].pSignalSemaphores or {}) do
		core.right(core.card.pending[one.cell] == nil, "vkQueueSubmit.pSignalSemaphores", "it was used before")
		core.card.pending[one.cell] = false
	end
	local code = call_vkQueueSubmit(a1, a2, a3, a4)
	if code >= 0 or code == -4 then core.card.pending[fence.cell] = true end
	if code >= 0 then
		for _, one in ipairs(pSubmits[1].pSignalSemaphores or {}) do core.card.pending[one.cell] = true end
	end
	for i = 1, #held do core.needs(fence.cell, held[i]) end
	return code
end
]==],
vkUpdateDescriptorSets = [==[
local core, library = ...
local kind_VkDevice = library.kinds.VkDevice
local type_VkWriteDescriptorSet = core.struct(library, "@VkWriteDescriptorSet")
local kind_VkDescriptorSet = library.kinds.VkDescriptorSet
local values_VkDescriptorType = { [2] = true, [7] = true }
local type_VkDescriptorImageInfo = core.struct(library, "@VkDescriptorImageInfo")
local kind_VkImageView = library.kinds.VkImageView
local function put_VkDescriptorImageInfo(p, v, held)
	if type(v) ~= "table" then core.refuse("VkDescriptorImageInfo", "a record", v) end
	core.handle("VkDescriptorImageInfo.imageView", kind_VkImageView, v.imageView)
	held[#held + 1] = v.imageView.cell
	p.imageView = v.imageView.cell.pointer
	p.imageLayout = 5
end
local type_VkDescriptorBufferInfo = core.struct(library, "@VkDescriptorBufferInfo")
local kind_VkBuffer = library.kinds.VkBuffer
local function put_VkDescriptorBufferInfo(p, v, held)
	if type(v) ~= "table" then core.refuse("VkDescriptorBufferInfo", "a record", v) end
	core.handle("VkDescriptorBufferInfo.buffer", kind_VkBuffer, v.buffer)
	held[#held + 1] = v.buffer.cell
	p.buffer = v.buffer.cell.pointer
	core.whole("VkDescriptorBufferInfo.range", v.range, 1, 9007199254740991)
	p.range = v.range
end
local function put_VkWriteDescriptorSet(p, v, held)
	if type(v) ~= "table" then core.refuse("VkWriteDescriptorSet", "a record", v) end
	p.sType = 35
	core.handle("VkWriteDescriptorSet.dstSet", kind_VkDescriptorSet, v.dstSet)
	held[#held + 1] = v.dstSet.cell
	p.dstSet = v.dstSet.cell.pointer
	core.whole("VkWriteDescriptorSet.dstBinding", v.dstBinding, 0, 4294967295)
	p.dstBinding = v.dstBinding
	p.descriptorCount = 1
	core.choice("VkWriteDescriptorSet.descriptorType", v.descriptorType, values_VkDescriptorType)
	p.descriptorType = v.descriptorType
	if v.pImageInfo ~= nil then
		core.some("VkWriteDescriptorSet.pImageInfo", v.pImageInfo, 1, 1)
		do
			local list, count = core.scratch(type_VkDescriptorImageInfo, #v.pImageInfo), #v.pImageInfo
			for i = 1, count do
				put_VkDescriptorImageInfo(list[i - 1], v.pImageInfo[i], held)
			end
			p.pImageInfo = list
		end
	end
	if v.pBufferInfo ~= nil then
		core.some("VkWriteDescriptorSet.pBufferInfo", v.pBufferInfo, 1, 1)
		do
			local list, count = core.scratch(type_VkDescriptorBufferInfo, #v.pBufferInfo), #v.pBufferInfo
			for i = 1, count do
				put_VkDescriptorBufferInfo(list[i - 1], v.pBufferInfo[i], held)
			end
			p.pBufferInfo = list
		end
	end
end
local call_vkUpdateDescriptorSets = core.through(library, "vkUpdateDescriptorSets", "void (*)(void *, uint32_t, const void *, uint32_t, const void *)")
return function(device, pDescriptorWrites)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkUpdateDescriptorSets.device", kind_VkDevice, device)
	held[#held + 1] = device.cell
	a1 = device.cell.pointer
	local a2 = #pDescriptorWrites
	local a3
	core.some("vkUpdateDescriptorSets.pDescriptorWrites", pDescriptorWrites, 1, 1024)
	do
		local list, count = core.scratch(type_VkWriteDescriptorSet, #pDescriptorWrites), #pDescriptorWrites
		for i = 1, count do
			put_VkWriteDescriptorSet(list[i - 1], pDescriptorWrites[i], held)
		end
		a3 = list
	end
	local a4 = 0
	local a5 = nil
	local whose = core.card.whose("vkUpdateDescriptorSets", held)
	for i = 2, #pDescriptorWrites do
		core.right(pDescriptorWrites[i].dstSet == pDescriptorWrites[1].dstSet, "vkUpdateDescriptorSets", "one set at a time")
	end
	call_vkUpdateDescriptorSets(a1, a2, a3, a4, a5)
	for i = 1, #held do core.needs(pDescriptorWrites[1].dstSet.cell, held[i]) end
end
]==],
vkWaitForFences = [==[
local core, library = ...
local kind_VkDevice = library.kinds.VkDevice
local type_address = core.struct(library, "void *")
local kind_VkFence = library.kinds.VkFence
local call_vkWaitForFences = core.through(library, "vkWaitForFences", "int32_t (*)(void *, uint32_t, const void *, uint32_t, uint64_t)")
return function(device, pFences, timeout)
	core.sweep()
	core.scratch_start()
	local held = {}
	local a1
	core.handle("vkWaitForFences.device", kind_VkDevice, device)
	held[#held + 1] = device.cell
	a1 = device.cell.pointer
	local a2 = #pFences
	local a3
	core.some("vkWaitForFences.pFences", pFences, 1, 1)
	do
		local list, count = core.scratch(type_address, #pFences), #pFences
		for i = 1, count do
			core.handle("vkWaitForFences.pFences", kind_VkFence, pFences[i])
			held[#held + 1] = pFences[i].cell
			list[i - 1] = pFences[i].cell.pointer
		end
		a3 = list
	end
	local a4 = 1
	local a5
	core.whole("vkWaitForFences.timeout", timeout, 0, 9007199254740991)
	a5 = timeout
	local whose = core.card.whose("vkWaitForFences", held)
	core.right(core.card.pending[pFences[1].cell], "vkWaitForFences.pFences", "nothing would ever signal it")
	local code = call_vkWaitForFences(a1, a2, a3, a4, a5)
	return code
end
]==],
} },
constants = {
VK_ACCESS_COLOR_ATTACHMENT_READ_BIT = 128,
VK_ACCESS_COLOR_ATTACHMENT_WRITE_BIT = 256,
VK_ACCESS_DEPTH_STENCIL_ATTACHMENT_READ_BIT = 512,
VK_ACCESS_DEPTH_STENCIL_ATTACHMENT_WRITE_BIT = 1024,
VK_ACCESS_HOST_READ_BIT = 8192,
VK_ACCESS_SHADER_READ_BIT = 32,
VK_ACCESS_TRANSFER_READ_BIT = 2048,
VK_ACCESS_TRANSFER_WRITE_BIT = 4096,
VK_ATTACHMENT_LOAD_OP_DONT_CARE = 2,
VK_ATTACHMENT_LOAD_OP_LOAD = 0,
VK_BUFFER_USAGE_INDEX_BUFFER_BIT = 64,
VK_BUFFER_USAGE_STORAGE_BUFFER_BIT = 32,
VK_BUFFER_USAGE_TRANSFER_DST_BIT = 2,
VK_BUFFER_USAGE_TRANSFER_SRC_BIT = 1,
VK_COMPARE_OP_ALWAYS = 7,
VK_COMPARE_OP_GREATER = 4,
VK_DESCRIPTOR_TYPE_SAMPLED_IMAGE = 2,
VK_DESCRIPTOR_TYPE_STORAGE_BUFFER = 7,
VK_DYNAMIC_STATE_SCISSOR = 1,
VK_DYNAMIC_STATE_VIEWPORT = 0,
VK_ERROR_DEVICE_LOST = -4,
VK_ERROR_FORMAT_NOT_SUPPORTED = -11,
VK_ERROR_OUT_OF_DEVICE_MEMORY = -2,
VK_ERROR_OUT_OF_HOST_MEMORY = -1,
VK_EXTERNAL_MEMORY_FEATURE_EXPORTABLE_BIT = 2,
VK_EXTERNAL_SEMAPHORE_FEATURE_EXPORTABLE_BIT = 1,
VK_FORMAT_B8G8R8A8_UNORM = 44,
VK_FORMAT_D32_SFLOAT = 126,
VK_FORMAT_FEATURE_COLOR_ATTACHMENT_BIT = 128,
VK_FORMAT_FEATURE_COLOR_ATTACHMENT_BLEND_BIT = 256,
VK_FORMAT_FEATURE_DEPTH_STENCIL_ATTACHMENT_BIT = 512,
VK_FORMAT_FEATURE_SAMPLED_IMAGE_BIT = 1,
VK_FORMAT_FEATURE_TRANSFER_DST_BIT = 32768,
VK_FORMAT_FEATURE_TRANSFER_SRC_BIT = 16384,
VK_FORMAT_R8_UNORM = 9,
VK_IMAGE_ASPECT_COLOR_BIT = 1,
VK_IMAGE_ASPECT_DEPTH_BIT = 2,
VK_IMAGE_LAYOUT_COLOR_ATTACHMENT_OPTIMAL = 2,
VK_IMAGE_LAYOUT_DEPTH_STENCIL_ATTACHMENT_OPTIMAL = 3,
VK_IMAGE_LAYOUT_GENERAL = 1,
VK_IMAGE_LAYOUT_SHADER_READ_ONLY_OPTIMAL = 5,
VK_IMAGE_LAYOUT_TRANSFER_DST_OPTIMAL = 7,
VK_IMAGE_LAYOUT_TRANSFER_SRC_OPTIMAL = 6,
VK_IMAGE_LAYOUT_UNDEFINED = 0,
VK_IMAGE_TILING_DRM_FORMAT_MODIFIER_EXT = 1000158000,
VK_IMAGE_TILING_OPTIMAL = 0,
VK_IMAGE_USAGE_COLOR_ATTACHMENT_BIT = 16,
VK_IMAGE_USAGE_DEPTH_STENCIL_ATTACHMENT_BIT = 32,
VK_IMAGE_USAGE_SAMPLED_BIT = 4,
VK_IMAGE_USAGE_TRANSFER_DST_BIT = 2,
VK_IMAGE_USAGE_TRANSFER_SRC_BIT = 1,
VK_INCOMPLETE = 5,
VK_INDEX_TYPE_UINT16 = 0,
VK_INDEX_TYPE_UINT32 = 1,
VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT = 1,
VK_MEMORY_PROPERTY_HOST_CACHED_BIT = 8,
VK_MEMORY_PROPERTY_HOST_COHERENT_BIT = 4,
VK_MEMORY_PROPERTY_HOST_VISIBLE_BIT = 2,
VK_NOT_READY = 1,
VK_PHYSICAL_DEVICE_TYPE_CPU = 4,
VK_PIPELINE_STAGE_BOTTOM_OF_PIPE_BIT = 8192,
VK_PIPELINE_STAGE_COLOR_ATTACHMENT_OUTPUT_BIT = 1024,
VK_PIPELINE_STAGE_EARLY_FRAGMENT_TESTS_BIT = 256,
VK_PIPELINE_STAGE_FRAGMENT_SHADER_BIT = 128,
VK_PIPELINE_STAGE_HOST_BIT = 16384,
VK_PIPELINE_STAGE_LATE_FRAGMENT_TESTS_BIT = 512,
VK_PIPELINE_STAGE_TOP_OF_PIPE_BIT = 1,
VK_PIPELINE_STAGE_TRANSFER_BIT = 4096,
VK_PIPELINE_STAGE_VERTEX_SHADER_BIT = 8,
VK_PRIMITIVE_TOPOLOGY_TRIANGLE_LIST = 3,
VK_PRIMITIVE_TOPOLOGY_TRIANGLE_STRIP = 4,
VK_QUEUE_FAMILY_FOREIGN_EXT = 4294967293,
VK_QUEUE_FAMILY_IGNORED = 4294967295,
VK_QUEUE_GRAPHICS_BIT = 1,
VK_SHADER_STAGE_FRAGMENT_BIT = 16,
VK_SHADER_STAGE_VERTEX_BIT = 1,
VK_SUCCESS = 0,
VK_TIMEOUT = 2,
} }
