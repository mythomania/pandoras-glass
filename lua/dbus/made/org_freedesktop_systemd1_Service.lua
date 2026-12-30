-- org.freedesktop.systemd1.Service, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.systemd1.Service.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
-- Nobody is told when these properties change: RestartUSecNext TimeoutAbortUSec WatchdogUSec WatchdogTimestamp WatchdogTimestampMonotonic NFileDescriptorStore FileDescriptorStorePreserve Slice ControlGroup ControlGroupId MemoryCurrent MemoryPeak MemorySwapCurrent MemorySwapPeak MemoryZSwapCurrent MemoryAvailable EffectiveMemoryMax EffectiveMemoryHigh CPUUsageNSec EffectiveCPUs EffectiveMemoryNodes TasksCurrent EffectiveTasksMax IPIngressBytes IPIngressPackets IPEgressBytes IPEgressPackets IOReadBytes IOReadOperations IOWriteBytes IOWriteOperations OOMKills ManagedOOMKills Delegate DelegateControllers DelegateSubgroup CPUWeight StartupCPUWeight CPUQuotaPerSecUSec CPUQuotaPeriodUSec AllowedCPUs StartupAllowedCPUs AllowedMemoryNodes StartupAllowedMemoryNodes CPUSetPartition IOAccounting IOWeight StartupIOWeight IODeviceWeight IOReadBandwidthMax IOWriteBandwidthMax IOReadIOPSMax IOWriteIOPSMax IODeviceLatencyTargetUSec MemoryAccounting MemoryMin MemoryLow StartupMemoryLow MemoryHigh StartupMemoryHigh MemoryMax StartupMemoryMax MemorySwapMax StartupMemorySwapMax MemoryZSwapMax StartupMemoryZSwapMax MemoryZSwapWriteback DevicePolicy DeviceAllow TasksAccounting TasksMax IPAccounting IPAddressAllow IPAddressDeny IPIngressFilterPath IPEgressFilterPath DisableControllers ManagedOOMSwap ManagedOOMMemoryPressure ManagedOOMMemoryPressureLimit ManagedOOMMemoryPressureDurationUSec ManagedOOMPreference OOMRules BPFProgram SocketBindAllow SocketBindDeny RestrictNetworkInterfaces BindNetworkInterface MemoryPressureWatch MemoryPressureThresholdUSec CPUPressureWatch CPUPressureThresholdUSec IOPressureWatch IOPressureThresholdUSec NFTSet CoredumpReceive StateDirectoryQuotaUsage CacheDirectoryQuotaUsage LogsDirectoryQuotaUsage
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.systemd1.Service"

--: Struct_ss = { item1 = String, item2 = String }
--: Struct_suuutuusu = { item1 = String, item2 = Number, item3 = Number, item4 = Number, item5 = wire.Integer64, item6 = Number, item7 = Number, item8 = String, item9 = Number }
--: DumpFileDescriptorStoreAnswer = { entries = List(Struct_suuutuusu) }
--: Struct_sus = { item1 = String, item2 = Number, item3 = String }
--: GetProcessesAnswer = { processes = List(Struct_sus) }
--: Struct_aiai = { item1 = List(Number), item2 = List(Number) }
--: Struct_sst = { item1 = String, item2 = String, item3 = wire.Integer64 }
--: Struct_sasbttttuii = { item1 = String, item2 = List(String), item3 = Boolean, item4 = wire.Integer64, item5 = wire.Integer64, item6 = wire.Integer64, item7 = wire.Integer64, item8 = Number, item9 = Number, item10 = Number }
--: Struct_sasasttttuii = { item1 = String, item2 = List(String), item3 = List(String), item4 = wire.Integer64, item5 = wire.Integer64, item6 = wire.Integer64, item7 = wire.Integer64, item8 = Number, item9 = Number, item10 = Number }
--: Struct_st = { item1 = String, item2 = wire.Integer64 }
--: Struct_iayu = { item1 = Number, item2 = String, item3 = Number }
--: Struct_iiqq = { item1 = Number, item2 = Number, item3 = Number, item4 = Number }
--: Struct_bas = { item1 = Boolean, item2 = List(String) }
--: Struct_iiss = { item1 = Number, item2 = Number, item3 = String, item4 = String }
--: Struct_sb = { item1 = String, item2 = Boolean }
--: Struct_sbaSssE = { item1 = String, item2 = Boolean, item3 = List(Struct_ss) }
--: Struct_ssbaSssE = { item1 = String, item2 = String, item3 = Boolean, item4 = List(Struct_ss) }
--: Struct_bs = { item1 = Boolean, item2 = String }
--: Struct_say = { item1 = String, item2 = String }
--: Struct_tus = { item1 = wire.Integer64, item2 = Number, item3 = String }
--: Struct_ssbt = { item1 = String, item2 = String, item3 = Boolean, item4 = wire.Integer64 }
--: Struct_tt = { item1 = wire.Integer64, item2 = wire.Integer64 }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Type = Optional(String),
--:     ExitType = Optional(String),
--:     Restart = Optional(String),
--:     RestartMode = Optional(String),
--:     PIDFile = Optional(String),
--:     NotifyAccess = Optional(String),
--:     RestartUSec = Optional(wire.Integer64),
--:     RestartSteps = Optional(Number),
--:     RestartMaxDelayUSec = Optional(wire.Integer64),
--:     RestartRandomizedDelayUSec = Optional(wire.Integer64),
--:     RestartUSecNext = Optional(wire.Integer64),
--:     TimeoutStartUSec = Optional(wire.Integer64),
--:     TimeoutStopUSec = Optional(wire.Integer64),
--:     TimeoutAbortUSec = Optional(wire.Integer64),
--:     TimeoutStartFailureMode = Optional(String),
--:     TimeoutStopFailureMode = Optional(String),
--:     RuntimeMaxUSec = Optional(wire.Integer64),
--:     RuntimeRandomizedExtraUSec = Optional(wire.Integer64),
--:     WatchdogUSec = Optional(wire.Integer64),
--:     WatchdogTimestamp = Optional(wire.Integer64),
--:     WatchdogTimestampMonotonic = Optional(wire.Integer64),
--:     RootDirectoryStartOnly = Optional(Boolean),
--:     RemainAfterExit = Optional(Boolean),
--:     GuessMainPID = Optional(Boolean),
--:     RestartPreventExitStatus = Optional(Struct_aiai),
--:     RestartForceExitStatus = Optional(Struct_aiai),
--:     SuccessExitStatus = Optional(Struct_aiai),
--:     MainPID = Optional(Number),
--:     ControlPID = Optional(Number),
--:     BusName = Optional(String),
--:     FileDescriptorStoreMax = Optional(Number),
--:     NFileDescriptorStore = Optional(Number),
--:     FileDescriptorStorePreserve = Optional(String),
--:     LUOSession = Optional(List(String)),
--:     StatusText = Optional(String),
--:     StatusErrno = Optional(Number),
--:     StatusBusError = Optional(String),
--:     StatusVarlinkError = Optional(String),
--:     Result = Optional(String),
--:     ReloadResult = Optional(String),
--:     CleanResult = Optional(String),
--:     LiveMountResult = Optional(String),
--:     USBFunctionDescriptors = Optional(String),
--:     USBFunctionStrings = Optional(String),
--:     UID = Optional(Number),
--:     GID = Optional(Number),
--:     NRestarts = Optional(Number),
--:     OOMPolicy = Optional(String),
--:     OpenFile = Optional(List(Struct_sst)),
--:     ExtraFileDescriptorNames = Optional(List(String)),
--:     ReloadSignal = Optional(Number),
--:     RefreshOnReload = Optional(List(String)),
--:     ExecMainStartTimestamp = Optional(wire.Integer64),
--:     ExecMainStartTimestampMonotonic = Optional(wire.Integer64),
--:     ExecMainExitTimestamp = Optional(wire.Integer64),
--:     ExecMainExitTimestampMonotonic = Optional(wire.Integer64),
--:     ExecMainHandoffTimestamp = Optional(wire.Integer64),
--:     ExecMainHandoffTimestampMonotonic = Optional(wire.Integer64),
--:     ExecMainPID = Optional(Number),
--:     ExecMainCode = Optional(Number),
--:     ExecMainStatus = Optional(Number),
--:     ExecCondition = Optional(List(Struct_sasbttttuii)),
--:     ExecConditionEx = Optional(List(Struct_sasasttttuii)),
--:     ExecStartPre = Optional(List(Struct_sasbttttuii)),
--:     ExecStartPreEx = Optional(List(Struct_sasasttttuii)),
--:     ExecStart = Optional(List(Struct_sasbttttuii)),
--:     ExecStartEx = Optional(List(Struct_sasasttttuii)),
--:     ExecStartPost = Optional(List(Struct_sasbttttuii)),
--:     ExecStartPostEx = Optional(List(Struct_sasasttttuii)),
--:     ExecReload = Optional(List(Struct_sasbttttuii)),
--:     ExecReloadEx = Optional(List(Struct_sasasttttuii)),
--:     ExecReloadPost = Optional(List(Struct_sasbttttuii)),
--:     ExecReloadPostEx = Optional(List(Struct_sasasttttuii)),
--:     ExecStop = Optional(List(Struct_sasbttttuii)),
--:     ExecStopEx = Optional(List(Struct_sasasttttuii)),
--:     ExecStopPost = Optional(List(Struct_sasbttttuii)),
--:     ExecStopPostEx = Optional(List(Struct_sasasttttuii)),
--:     Slice = Optional(String),
--:     ControlGroup = Optional(String),
--:     ControlGroupId = Optional(wire.Integer64),
--:     MemoryCurrent = Optional(wire.Integer64),
--:     MemoryPeak = Optional(wire.Integer64),
--:     MemorySwapCurrent = Optional(wire.Integer64),
--:     MemorySwapPeak = Optional(wire.Integer64),
--:     MemoryZSwapCurrent = Optional(wire.Integer64),
--:     MemoryAvailable = Optional(wire.Integer64),
--:     EffectiveMemoryMax = Optional(wire.Integer64),
--:     EffectiveMemoryHigh = Optional(wire.Integer64),
--:     CPUUsageNSec = Optional(wire.Integer64),
--:     EffectiveCPUs = Optional(String),
--:     EffectiveMemoryNodes = Optional(String),
--:     TasksCurrent = Optional(wire.Integer64),
--:     EffectiveTasksMax = Optional(wire.Integer64),
--:     IPIngressBytes = Optional(wire.Integer64),
--:     IPIngressPackets = Optional(wire.Integer64),
--:     IPEgressBytes = Optional(wire.Integer64),
--:     IPEgressPackets = Optional(wire.Integer64),
--:     IOReadBytes = Optional(wire.Integer64),
--:     IOReadOperations = Optional(wire.Integer64),
--:     IOWriteBytes = Optional(wire.Integer64),
--:     IOWriteOperations = Optional(wire.Integer64),
--:     OOMKills = Optional(wire.Integer64),
--:     ManagedOOMKills = Optional(wire.Integer64),
--:     Delegate = Optional(Boolean),
--:     DelegateControllers = Optional(List(String)),
--:     DelegateSubgroup = Optional(String),
--:     CPUWeight = Optional(wire.Integer64),
--:     StartupCPUWeight = Optional(wire.Integer64),
--:     CPUQuotaPerSecUSec = Optional(wire.Integer64),
--:     CPUQuotaPeriodUSec = Optional(wire.Integer64),
--:     AllowedCPUs = Optional(String),
--:     StartupAllowedCPUs = Optional(String),
--:     AllowedMemoryNodes = Optional(String),
--:     StartupAllowedMemoryNodes = Optional(String),
--:     CPUSetPartition = Optional(String),
--:     IOAccounting = Optional(Boolean),
--:     IOWeight = Optional(wire.Integer64),
--:     StartupIOWeight = Optional(wire.Integer64),
--:     IODeviceWeight = Optional(List(Struct_st)),
--:     IOReadBandwidthMax = Optional(List(Struct_st)),
--:     IOWriteBandwidthMax = Optional(List(Struct_st)),
--:     IOReadIOPSMax = Optional(List(Struct_st)),
--:     IOWriteIOPSMax = Optional(List(Struct_st)),
--:     IODeviceLatencyTargetUSec = Optional(List(Struct_st)),
--:     MemoryAccounting = Optional(Boolean),
--:     MemoryMin = Optional(wire.Integer64),
--:     MemoryLow = Optional(wire.Integer64),
--:     StartupMemoryLow = Optional(wire.Integer64),
--:     MemoryHigh = Optional(wire.Integer64),
--:     StartupMemoryHigh = Optional(wire.Integer64),
--:     MemoryMax = Optional(wire.Integer64),
--:     StartupMemoryMax = Optional(wire.Integer64),
--:     MemorySwapMax = Optional(wire.Integer64),
--:     StartupMemorySwapMax = Optional(wire.Integer64),
--:     MemoryZSwapMax = Optional(wire.Integer64),
--:     StartupMemoryZSwapMax = Optional(wire.Integer64),
--:     MemoryZSwapWriteback = Optional(Boolean),
--:     DevicePolicy = Optional(String),
--:     DeviceAllow = Optional(List(Struct_ss)),
--:     TasksAccounting = Optional(Boolean),
--:     TasksMax = Optional(wire.Integer64),
--:     IPAccounting = Optional(Boolean),
--:     IPAddressAllow = Optional(List(Struct_iayu)),
--:     IPAddressDeny = Optional(List(Struct_iayu)),
--:     IPIngressFilterPath = Optional(List(String)),
--:     IPEgressFilterPath = Optional(List(String)),
--:     DisableControllers = Optional(List(String)),
--:     ManagedOOMSwap = Optional(String),
--:     ManagedOOMMemoryPressure = Optional(String),
--:     ManagedOOMMemoryPressureLimit = Optional(Number),
--:     ManagedOOMMemoryPressureDurationUSec = Optional(wire.Integer64),
--:     ManagedOOMPreference = Optional(String),
--:     OOMRules = Optional(List(String)),
--:     BPFProgram = Optional(List(Struct_ss)),
--:     SocketBindAllow = Optional(List(Struct_iiqq)),
--:     SocketBindDeny = Optional(List(Struct_iiqq)),
--:     RestrictNetworkInterfaces = Optional(Struct_bas),
--:     BindNetworkInterface = Optional(String),
--:     MemoryPressureWatch = Optional(String),
--:     MemoryPressureThresholdUSec = Optional(wire.Integer64),
--:     CPUPressureWatch = Optional(String),
--:     CPUPressureThresholdUSec = Optional(wire.Integer64),
--:     IOPressureWatch = Optional(String),
--:     IOPressureThresholdUSec = Optional(wire.Integer64),
--:     NFTSet = Optional(List(Struct_iiss)),
--:     CoredumpReceive = Optional(Boolean),
--:     Environment = Optional(List(String)),
--:     EnvironmentFiles = Optional(List(Struct_sb)),
--:     PassEnvironment = Optional(List(String)),
--:     UnsetEnvironment = Optional(List(String)),
--:     UMask = Optional(Number),
--:     LimitCPU = Optional(wire.Integer64),
--:     LimitCPUSoft = Optional(wire.Integer64),
--:     LimitFSIZE = Optional(wire.Integer64),
--:     LimitFSIZESoft = Optional(wire.Integer64),
--:     LimitDATA = Optional(wire.Integer64),
--:     LimitDATASoft = Optional(wire.Integer64),
--:     LimitSTACK = Optional(wire.Integer64),
--:     LimitSTACKSoft = Optional(wire.Integer64),
--:     LimitCORE = Optional(wire.Integer64),
--:     LimitCORESoft = Optional(wire.Integer64),
--:     LimitRSS = Optional(wire.Integer64),
--:     LimitRSSSoft = Optional(wire.Integer64),
--:     LimitNOFILE = Optional(wire.Integer64),
--:     LimitNOFILESoft = Optional(wire.Integer64),
--:     LimitAS = Optional(wire.Integer64),
--:     LimitASSoft = Optional(wire.Integer64),
--:     LimitNPROC = Optional(wire.Integer64),
--:     LimitNPROCSoft = Optional(wire.Integer64),
--:     LimitMEMLOCK = Optional(wire.Integer64),
--:     LimitMEMLOCKSoft = Optional(wire.Integer64),
--:     LimitLOCKS = Optional(wire.Integer64),
--:     LimitLOCKSSoft = Optional(wire.Integer64),
--:     LimitSIGPENDING = Optional(wire.Integer64),
--:     LimitSIGPENDINGSoft = Optional(wire.Integer64),
--:     LimitMSGQUEUE = Optional(wire.Integer64),
--:     LimitMSGQUEUESoft = Optional(wire.Integer64),
--:     LimitNICE = Optional(wire.Integer64),
--:     LimitNICESoft = Optional(wire.Integer64),
--:     LimitRTPRIO = Optional(wire.Integer64),
--:     LimitRTPRIOSoft = Optional(wire.Integer64),
--:     LimitRTTIME = Optional(wire.Integer64),
--:     LimitRTTIMESoft = Optional(wire.Integer64),
--:     WorkingDirectory = Optional(String),
--:     RootDirectory = Optional(String),
--:     RootImage = Optional(String),
--:     RootImageOptions = Optional(List(Struct_ss)),
--:     RootHash = Optional(String),
--:     RootHashPath = Optional(String),
--:     RootHashSignature = Optional(String),
--:     RootHashSignaturePath = Optional(String),
--:     RootVerity = Optional(String),
--:     RootEphemeral = Optional(Boolean),
--:     RootMStack = Optional(String),
--:     ExtensionDirectories = Optional(List(String)),
--:     ExtensionImages = Optional(List(Struct_sbaSssE)),
--:     MountImages = Optional(List(Struct_ssbaSssE)),
--:     OOMScoreAdjust = Optional(Number),
--:     CoredumpFilter = Optional(wire.Integer64),
--:     Nice = Optional(Number),
--:     IOSchedulingClass = Optional(Number),
--:     IOSchedulingPriority = Optional(Number),
--:     CPUSchedulingPolicy = Optional(Number),
--:     CPUSchedulingPriority = Optional(Number),
--:     CPUAffinity = Optional(String),
--:     CPUAffinityFromNUMA = Optional(Boolean),
--:     NUMAPolicy = Optional(Number),
--:     NUMAMask = Optional(String),
--:     TimerSlackNSec = Optional(wire.Integer64),
--:     CPUSchedulingResetOnFork = Optional(Boolean),
--:     NonBlocking = Optional(Boolean),
--:     StandardInput = Optional(String),
--:     StandardInputFileDescriptorName = Optional(String),
--:     StandardInputData = Optional(String),
--:     StandardOutput = Optional(String),
--:     StandardOutputFileDescriptorName = Optional(String),
--:     StandardError = Optional(String),
--:     StandardErrorFileDescriptorName = Optional(String),
--:     TTYPath = Optional(String),
--:     TTYReset = Optional(Boolean),
--:     TTYVHangup = Optional(Boolean),
--:     TTYVTDisallocate = Optional(Boolean),
--:     TTYRows = Optional(Number),
--:     TTYColumns = Optional(Number),
--:     SyslogPriority = Optional(Number),
--:     SyslogIdentifier = Optional(String),
--:     SyslogLevelPrefix = Optional(Boolean),
--:     SyslogLevel = Optional(Number),
--:     SyslogFacility = Optional(Number),
--:     LogLevelMax = Optional(Number),
--:     LogRateLimitIntervalUSec = Optional(wire.Integer64),
--:     LogRateLimitBurst = Optional(Number),
--:     LogExtraFields = Optional(List(String)),
--:     LogFilterPatterns = Optional(List(Struct_bs)),
--:     LogNamespace = Optional(String),
--:     SecureBits = Optional(Number),
--:     CapabilityBoundingSet = Optional(wire.Integer64),
--:     AmbientCapabilities = Optional(wire.Integer64),
--:     User = Optional(String),
--:     Group = Optional(String),
--:     DynamicUser = Optional(Boolean),
--:     SetLoginEnvironment = Optional(Boolean),
--:     RemoveIPC = Optional(Boolean),
--:     SetCredential = Optional(List(Struct_say)),
--:     SetCredentialEncrypted = Optional(List(Struct_say)),
--:     LoadCredential = Optional(List(Struct_ss)),
--:     LoadCredentialEncrypted = Optional(List(Struct_ss)),
--:     ImportCredential = Optional(List(String)),
--:     ImportCredentialEx = Optional(List(Struct_ss)),
--:     SupplementaryGroups = Optional(List(String)),
--:     PAMName = Optional(String),
--:     ReadWritePaths = Optional(List(String)),
--:     ReadOnlyPaths = Optional(List(String)),
--:     InaccessiblePaths = Optional(List(String)),
--:     ExecPaths = Optional(List(String)),
--:     NoExecPaths = Optional(List(String)),
--:     ExecSearchPath = Optional(List(String)),
--:     MountFlags = Optional(wire.Integer64),
--:     PrivateTmp = Optional(Boolean),
--:     PrivateTmpEx = Optional(String),
--:     PrivateDevices = Optional(Boolean),
--:     ProtectClock = Optional(Boolean),
--:     ProtectKernelTunables = Optional(Boolean),
--:     ProtectKernelModules = Optional(Boolean),
--:     ProtectKernelLogs = Optional(Boolean),
--:     ProtectControlGroups = Optional(Boolean),
--:     ProtectControlGroupsEx = Optional(String),
--:     PrivateNetwork = Optional(Boolean),
--:     PrivateUsers = Optional(Boolean),
--:     PrivateUsersEx = Optional(String),
--:     PrivateMounts = Optional(Boolean),
--:     PrivateIPC = Optional(Boolean),
--:     PrivatePIDs = Optional(String),
--:     ProtectHome = Optional(String),
--:     ProtectSystem = Optional(String),
--:     SameProcessGroup = Optional(Boolean),
--:     UtmpIdentifier = Optional(String),
--:     UtmpMode = Optional(String),
--:     SELinuxContext = Optional(Struct_bs),
--:     AppArmorProfile = Optional(Struct_bs),
--:     SmackProcessLabel = Optional(Struct_bs),
--:     IgnoreSIGPIPE = Optional(Boolean),
--:     NoNewPrivileges = Optional(Boolean),
--:     SystemCallFilter = Optional(Struct_bas),
--:     SystemCallArchitectures = Optional(List(String)),
--:     SystemCallErrorNumber = Optional(Number),
--:     SystemCallLog = Optional(Struct_bas),
--:     Personality = Optional(String),
--:     LockPersonality = Optional(Boolean),
--:     RestrictAddressFamilies = Optional(Struct_bas),
--:     RuntimeDirectorySymlink = Optional(List(Struct_sst)),
--:     RuntimeDirectoryPreserve = Optional(String),
--:     RuntimeDirectoryMode = Optional(Number),
--:     RuntimeDirectory = Optional(List(String)),
--:     StateDirectorySymlink = Optional(List(Struct_sst)),
--:     StateDirectoryMode = Optional(Number),
--:     StateDirectoryAccounting = Optional(Boolean),
--:     StateDirectoryQuota = Optional(Struct_tus),
--:     StateDirectory = Optional(List(String)),
--:     CacheDirectorySymlink = Optional(List(Struct_sst)),
--:     CacheDirectoryMode = Optional(Number),
--:     CacheDirectoryAccounting = Optional(Boolean),
--:     CacheDirectoryQuota = Optional(Struct_tus),
--:     CacheDirectory = Optional(List(String)),
--:     LogsDirectorySymlink = Optional(List(Struct_sst)),
--:     LogsDirectoryMode = Optional(Number),
--:     LogsDirectoryAccounting = Optional(Boolean),
--:     LogsDirectoryQuota = Optional(Struct_tus),
--:     LogsDirectory = Optional(List(String)),
--:     ConfigurationDirectoryMode = Optional(Number),
--:     ConfigurationDirectory = Optional(List(String)),
--:     TimeoutCleanUSec = Optional(wire.Integer64),
--:     MemoryDenyWriteExecute = Optional(Boolean),
--:     RestrictRealtime = Optional(Boolean),
--:     RestrictSUIDSGID = Optional(Boolean),
--:     RestrictNamespaces = Optional(wire.Integer64),
--:     DelegateNamespaces = Optional(wire.Integer64),
--:     RestrictFileSystems = Optional(Struct_bas),
--:     BindPaths = Optional(List(Struct_ssbt)),
--:     BindReadOnlyPaths = Optional(List(Struct_ssbt)),
--:     TemporaryFileSystem = Optional(List(Struct_ss)),
--:     MountAPIVFS = Optional(Boolean),
--:     BindLogSockets = Optional(Boolean),
--:     KeyringMode = Optional(String),
--:     ProtectProc = Optional(String),
--:     ProcSubset = Optional(String),
--:     ProtectHostname = Optional(Boolean),
--:     ProtectHostnameEx = Optional(Struct_ss),
--:     PrivateBPF = Optional(String),
--:     BPFDelegateCommands = Optional(String),
--:     BPFDelegateMaps = Optional(String),
--:     BPFDelegatePrograms = Optional(String),
--:     BPFDelegateAttachments = Optional(String),
--:     MemoryKSM = Optional(Boolean),
--:     MemoryTHP = Optional(String),
--:     UserNamespacePath = Optional(String),
--:     NetworkNamespacePath = Optional(String),
--:     IPCNamespacePath = Optional(String),
--:     RootImagePolicy = Optional(String),
--:     MountImagePolicy = Optional(String),
--:     ExtensionImagePolicy = Optional(String),
--:     StateDirectoryQuotaUsage = Optional(Struct_tt),
--:     CacheDirectoryQuotaUsage = Optional(Struct_tt),
--:     LogsDirectoryQuotaUsage = Optional(Struct_tt),
--:     KillMode = Optional(String),
--:     KillSignal = Optional(Number),
--:     RestartKillSignal = Optional(Number),
--:     FinalKillSignal = Optional(Number),
--:     SendSIGKILL = Optional(Boolean),
--:     SendSIGHUP = Optional(Boolean),
--:     WatchdogSignal = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local reading = {}
local writing = {}

function reading.SsuuutuusuE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_suuutuusu)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:u(), item3 = from:u(), item4 = from:u(), item5 = from:t(), item6 = from:u(), item7 = from:u(), item8 = from:s(), item9 = from:u() }
	--: is(struct, Struct_suuutuusu)
	return struct
end

function reading.aSsuuutuusuE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_suuutuusu))
	local list = wire.items(from, 8, reading.SsuuutuusuE)
	--: is(list, List(Struct_suuutuusu))
	return list
end

function reading.SsusE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_sus)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:u(), item3 = from:s() }
	--: is(struct, Struct_sus)
	return struct
end

function reading.aSsusE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_sus))
	local list = wire.items(from, 8, reading.SsusE)
	--: is(list, List(Struct_sus))
	return list
end

function reading.ai(from)
	--: is(from, wire.Reader)
	--: returns(List(Number))
	local list = wire.items(from, 4, calls.readers.i)
	--: is(list, List(Number))
	return list
end

function reading.SaiaiE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_aiai)
	from:struct()
	local struct = { item1 = reading.ai(from), item2 = reading.ai(from) }
	--: is(struct, Struct_aiai)
	return struct
end

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.s)
	--: is(list, List(String))
	return list
end

function reading.SsstE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_sst)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:s(), item3 = from:t() }
	--: is(struct, Struct_sst)
	return struct
end

function reading.aSsstE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_sst))
	local list = wire.items(from, 8, reading.SsstE)
	--: is(list, List(Struct_sst))
	return list
end

function reading.SsasbttttuiiE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_sasbttttuii)
	from:struct()
	local struct = { item1 = from:s(), item2 = reading.as(from), item3 = from:b(), item4 = from:t(), item5 = from:t(), item6 = from:t(), item7 = from:t(), item8 = from:u(), item9 = from:i(), item10 = from:i() }
	--: is(struct, Struct_sasbttttuii)
	return struct
end

function reading.aSsasbttttuiiE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_sasbttttuii))
	local list = wire.items(from, 8, reading.SsasbttttuiiE)
	--: is(list, List(Struct_sasbttttuii))
	return list
end

function reading.SsasasttttuiiE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_sasasttttuii)
	from:struct()
	local struct = { item1 = from:s(), item2 = reading.as(from), item3 = reading.as(from), item4 = from:t(), item5 = from:t(), item6 = from:t(), item7 = from:t(), item8 = from:u(), item9 = from:i(), item10 = from:i() }
	--: is(struct, Struct_sasasttttuii)
	return struct
end

function reading.aSsasasttttuiiE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_sasasttttuii))
	local list = wire.items(from, 8, reading.SsasasttttuiiE)
	--: is(list, List(Struct_sasasttttuii))
	return list
end

function reading.SstE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_st)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:t() }
	--: is(struct, Struct_st)
	return struct
end

function reading.aSstE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_st))
	local list = wire.items(from, 8, reading.SstE)
	--: is(list, List(Struct_st))
	return list
end

function reading.SssE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_ss)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:s() }
	--: is(struct, Struct_ss)
	return struct
end

function reading.aSssE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_ss))
	local list = wire.items(from, 8, reading.SssE)
	--: is(list, List(Struct_ss))
	return list
end

function reading.SiayuE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_iayu)
	from:struct()
	local struct = { item1 = from:i(), item2 = from:ay(), item3 = from:u() }
	--: is(struct, Struct_iayu)
	return struct
end

function reading.aSiayuE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_iayu))
	local list = wire.items(from, 8, reading.SiayuE)
	--: is(list, List(Struct_iayu))
	return list
end

function reading.SiiqqE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_iiqq)
	from:struct()
	local struct = { item1 = from:i(), item2 = from:i(), item3 = from:q(), item4 = from:q() }
	--: is(struct, Struct_iiqq)
	return struct
end

function reading.aSiiqqE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_iiqq))
	local list = wire.items(from, 8, reading.SiiqqE)
	--: is(list, List(Struct_iiqq))
	return list
end

function reading.SbasE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_bas)
	from:struct()
	local struct = { item1 = from:b(), item2 = reading.as(from) }
	--: is(struct, Struct_bas)
	return struct
end

function reading.SiissE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_iiss)
	from:struct()
	local struct = { item1 = from:i(), item2 = from:i(), item3 = from:s(), item4 = from:s() }
	--: is(struct, Struct_iiss)
	return struct
end

function reading.aSiissE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_iiss))
	local list = wire.items(from, 8, reading.SiissE)
	--: is(list, List(Struct_iiss))
	return list
end

function reading.SsbE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_sb)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:b() }
	--: is(struct, Struct_sb)
	return struct
end

function reading.aSsbE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_sb))
	local list = wire.items(from, 8, reading.SsbE)
	--: is(list, List(Struct_sb))
	return list
end

function reading.SsbaSssEE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_sbaSssE)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:b(), item3 = reading.aSssE(from) }
	--: is(struct, Struct_sbaSssE)
	return struct
end

function reading.aSsbaSssEE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_sbaSssE))
	local list = wire.items(from, 8, reading.SsbaSssEE)
	--: is(list, List(Struct_sbaSssE))
	return list
end

function reading.SssbaSssEE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_ssbaSssE)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:s(), item3 = from:b(), item4 = reading.aSssE(from) }
	--: is(struct, Struct_ssbaSssE)
	return struct
end

function reading.aSssbaSssEE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_ssbaSssE))
	local list = wire.items(from, 8, reading.SssbaSssEE)
	--: is(list, List(Struct_ssbaSssE))
	return list
end

function reading.aay(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.ay)
	--: is(list, List(String))
	return list
end

function reading.SbsE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_bs)
	from:struct()
	local struct = { item1 = from:b(), item2 = from:s() }
	--: is(struct, Struct_bs)
	return struct
end

function reading.aSbsE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_bs))
	local list = wire.items(from, 8, reading.SbsE)
	--: is(list, List(Struct_bs))
	return list
end

function reading.SsayE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_say)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:ay() }
	--: is(struct, Struct_say)
	return struct
end

function reading.aSsayE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_say))
	local list = wire.items(from, 8, reading.SsayE)
	--: is(list, List(Struct_say))
	return list
end

function reading.StusE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_tus)
	from:struct()
	local struct = { item1 = from:t(), item2 = from:u(), item3 = from:s() }
	--: is(struct, Struct_tus)
	return struct
end

function reading.SssbtE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_ssbt)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:s(), item3 = from:b(), item4 = from:t() }
	--: is(struct, Struct_ssbt)
	return struct
end

function reading.aSssbtE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_ssbt))
	local list = wire.items(from, 8, reading.SssbtE)
	--: is(list, List(Struct_ssbt))
	return list
end

function reading.SttE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_tt)
	from:struct()
	local struct = { item1 = from:t(), item2 = from:t() }
	--: is(struct, Struct_tt)
	return struct
end

function writing.SssE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Struct_ss)
	--: returns()
	to:struct()
	to:s(value.item1)
	to:s(value.item2)
end

function writing.aSssE(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Struct_ss))
	--: returns()
	wire.write_items(to, 8, value, writing.SssE)
end

function writing.au(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Number))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.u)
end

function call.BindMount(object, source, destination, read_only, mkdir, options, done)
	--: is(object, services.ObjectProxy)
	--: is(source, String)
	--: is(destination, String)
	--: is(read_only, Boolean)
	--: is(mkdir, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "BindMount", signature = "ssbb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(source)
		to:s(destination)
		to:b(read_only)
		to:b(mkdir)
	end }, "", calls.read_empty_reply, done)
end

function call.MountImage(object, source, destination, read_only, mkdir, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(source, String)
	--: is(destination, String)
	--: is(read_only, Boolean)
	--: is(mkdir, Boolean)
	--: is(options_, List(Struct_ss))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "MountImage", signature = "ssbba(ss)", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(source)
		to:s(destination)
		to:b(read_only)
		to:b(mkdir)
		writing.aSssE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function call.DumpFileDescriptorStore(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(DumpFileDescriptorStoreAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "DumpFileDescriptorStore", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a(suuutuusu)", function(from)
		--: is(from, wire.Reader)
		local all = { entries = reading.aSsuuutuusuE(from) }
		--: is(all, DumpFileDescriptorStoreAnswer)
		return all
	end, done)
end

function call.GetProcesses(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetProcessesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetProcesses", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a(sus)", function(from)
		--: is(from, wire.Reader)
		local all = { processes = reading.aSsusE(from) }
		--: is(all, GetProcessesAnswer)
		return all
	end, done)
end

function call.AttachProcesses(object, subcgroup, pids, options, done)
	--: is(object, services.ObjectProxy)
	--: is(subcgroup, String)
	--: is(pids, List(Number))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AttachProcesses", signature = "sau", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(subcgroup)
		writing.au(to, pids)
	end }, "", calls.read_empty_reply, done)
end

function call.RemoveSubgroup(object, subcgroup, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(subcgroup, String)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RemoveSubgroup", signature = "st", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(subcgroup)
		to:t(flags)
	end }, "", calls.read_empty_reply, done)
end

function read.Type(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Type", "s", calls.readers.s, options, done)
end

function read.ExitType(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExitType", "s", calls.readers.s, options, done)
end

function read.Restart(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Restart", "s", calls.readers.s, options, done)
end

function read.RestartMode(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RestartMode", "s", calls.readers.s, options, done)
end

function read.PIDFile(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PIDFile", "s", calls.readers.s, options, done)
end

function read.NotifyAccess(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NotifyAccess", "s", calls.readers.s, options, done)
end

function read.RestartUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RestartUSec", "t", calls.readers.t, options, done)
end

function read.RestartSteps(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RestartSteps", "u", calls.readers.u, options, done)
end

function read.RestartMaxDelayUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RestartMaxDelayUSec", "t", calls.readers.t, options, done)
end

function read.RestartRandomizedDelayUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RestartRandomizedDelayUSec", "t", calls.readers.t, options, done)
end

function read.RestartUSecNext(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RestartUSecNext", "t", calls.readers.t, options, done)
end

function read.TimeoutStartUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TimeoutStartUSec", "t", calls.readers.t, options, done)
end

function read.TimeoutStopUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TimeoutStopUSec", "t", calls.readers.t, options, done)
end

function read.TimeoutAbortUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TimeoutAbortUSec", "t", calls.readers.t, options, done)
end

function read.TimeoutStartFailureMode(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TimeoutStartFailureMode", "s", calls.readers.s, options, done)
end

function read.TimeoutStopFailureMode(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TimeoutStopFailureMode", "s", calls.readers.s, options, done)
end

function read.RuntimeMaxUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RuntimeMaxUSec", "t", calls.readers.t, options, done)
end

function read.RuntimeRandomizedExtraUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RuntimeRandomizedExtraUSec", "t", calls.readers.t, options, done)
end

function read.WatchdogUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "WatchdogUSec", "t", calls.readers.t, options, done)
end

function read.WatchdogTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "WatchdogTimestamp", "t", calls.readers.t, options, done)
end

function read.WatchdogTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "WatchdogTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.RootDirectoryStartOnly(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RootDirectoryStartOnly", "b", calls.readers.b, options, done)
end

function read.RemainAfterExit(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RemainAfterExit", "b", calls.readers.b, options, done)
end

function read.GuessMainPID(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "GuessMainPID", "b", calls.readers.b, options, done)
end

function read.RestartPreventExitStatus(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_aiai), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RestartPreventExitStatus", "(aiai)", reading.SaiaiE, options, done)
end

function read.RestartForceExitStatus(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_aiai), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RestartForceExitStatus", "(aiai)", reading.SaiaiE, options, done)
end

function read.SuccessExitStatus(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_aiai), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SuccessExitStatus", "(aiai)", reading.SaiaiE, options, done)
end

function read.MainPID(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MainPID", "u", calls.readers.u, options, done)
end

function read.ControlPID(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ControlPID", "u", calls.readers.u, options, done)
end

function read.BusName(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "BusName", "s", calls.readers.s, options, done)
end

function read.FileDescriptorStoreMax(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "FileDescriptorStoreMax", "u", calls.readers.u, options, done)
end

function read.NFileDescriptorStore(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NFileDescriptorStore", "u", calls.readers.u, options, done)
end

function read.FileDescriptorStorePreserve(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "FileDescriptorStorePreserve", "s", calls.readers.s, options, done)
end

function read.LUOSession(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LUOSession", "as", reading.as, options, done)
end

function read.StatusText(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StatusText", "s", calls.readers.s, options, done)
end

function read.StatusErrno(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StatusErrno", "i", calls.readers.i, options, done)
end

function read.StatusBusError(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StatusBusError", "s", calls.readers.s, options, done)
end

function read.StatusVarlinkError(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StatusVarlinkError", "s", calls.readers.s, options, done)
end

function read.Result(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Result", "s", calls.readers.s, options, done)
end

function read.ReloadResult(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ReloadResult", "s", calls.readers.s, options, done)
end

function read.CleanResult(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CleanResult", "s", calls.readers.s, options, done)
end

function read.LiveMountResult(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LiveMountResult", "s", calls.readers.s, options, done)
end

function read.USBFunctionDescriptors(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "USBFunctionDescriptors", "s", calls.readers.s, options, done)
end

function read.USBFunctionStrings(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "USBFunctionStrings", "s", calls.readers.s, options, done)
end

function read.UID(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UID", "u", calls.readers.u, options, done)
end

function read.GID(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "GID", "u", calls.readers.u, options, done)
end

function read.NRestarts(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NRestarts", "u", calls.readers.u, options, done)
end

function read.OOMPolicy(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OOMPolicy", "s", calls.readers.s, options, done)
end

function read.OpenFile(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_sst)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OpenFile", "a(sst)", reading.aSsstE, options, done)
end

function read.ExtraFileDescriptorNames(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExtraFileDescriptorNames", "as", reading.as, options, done)
end

function read.ReloadSignal(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ReloadSignal", "i", calls.readers.i, options, done)
end

function read.RefreshOnReload(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RefreshOnReload", "as", reading.as, options, done)
end

function read.ExecMainStartTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExecMainStartTimestamp", "t", calls.readers.t, options, done)
end

function read.ExecMainStartTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExecMainStartTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.ExecMainExitTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExecMainExitTimestamp", "t", calls.readers.t, options, done)
end

function read.ExecMainExitTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExecMainExitTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.ExecMainHandoffTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExecMainHandoffTimestamp", "t", calls.readers.t, options, done)
end

function read.ExecMainHandoffTimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExecMainHandoffTimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.ExecMainPID(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExecMainPID", "u", calls.readers.u, options, done)
end

function read.ExecMainCode(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExecMainCode", "i", calls.readers.i, options, done)
end

function read.ExecMainStatus(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExecMainStatus", "i", calls.readers.i, options, done)
end

function read.ExecCondition(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_sasbttttuii)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExecCondition", "a(sasbttttuii)", reading.aSsasbttttuiiE, options, done)
end

function read.ExecConditionEx(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_sasasttttuii)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExecConditionEx", "a(sasasttttuii)", reading.aSsasasttttuiiE, options, done)
end

function read.ExecStartPre(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_sasbttttuii)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExecStartPre", "a(sasbttttuii)", reading.aSsasbttttuiiE, options, done)
end

function read.ExecStartPreEx(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_sasasttttuii)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExecStartPreEx", "a(sasasttttuii)", reading.aSsasasttttuiiE, options, done)
end

function read.ExecStart(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_sasbttttuii)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExecStart", "a(sasbttttuii)", reading.aSsasbttttuiiE, options, done)
end

function read.ExecStartEx(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_sasasttttuii)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExecStartEx", "a(sasasttttuii)", reading.aSsasasttttuiiE, options, done)
end

function read.ExecStartPost(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_sasbttttuii)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExecStartPost", "a(sasbttttuii)", reading.aSsasbttttuiiE, options, done)
end

function read.ExecStartPostEx(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_sasasttttuii)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExecStartPostEx", "a(sasasttttuii)", reading.aSsasasttttuiiE, options, done)
end

function read.ExecReload(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_sasbttttuii)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExecReload", "a(sasbttttuii)", reading.aSsasbttttuiiE, options, done)
end

function read.ExecReloadEx(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_sasasttttuii)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExecReloadEx", "a(sasasttttuii)", reading.aSsasasttttuiiE, options, done)
end

function read.ExecReloadPost(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_sasbttttuii)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExecReloadPost", "a(sasbttttuii)", reading.aSsasbttttuiiE, options, done)
end

function read.ExecReloadPostEx(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_sasasttttuii)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExecReloadPostEx", "a(sasasttttuii)", reading.aSsasasttttuiiE, options, done)
end

function read.ExecStop(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_sasbttttuii)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExecStop", "a(sasbttttuii)", reading.aSsasbttttuiiE, options, done)
end

function read.ExecStopEx(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_sasasttttuii)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExecStopEx", "a(sasasttttuii)", reading.aSsasasttttuiiE, options, done)
end

function read.ExecStopPost(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_sasbttttuii)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExecStopPost", "a(sasbttttuii)", reading.aSsasbttttuiiE, options, done)
end

function read.ExecStopPostEx(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_sasasttttuii)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExecStopPostEx", "a(sasasttttuii)", reading.aSsasasttttuiiE, options, done)
end

function read.Slice(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Slice", "s", calls.readers.s, options, done)
end

function read.ControlGroup(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ControlGroup", "s", calls.readers.s, options, done)
end

function read.ControlGroupId(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ControlGroupId", "t", calls.readers.t, options, done)
end

function read.MemoryCurrent(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemoryCurrent", "t", calls.readers.t, options, done)
end

function read.MemoryPeak(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemoryPeak", "t", calls.readers.t, options, done)
end

function read.MemorySwapCurrent(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemorySwapCurrent", "t", calls.readers.t, options, done)
end

function read.MemorySwapPeak(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemorySwapPeak", "t", calls.readers.t, options, done)
end

function read.MemoryZSwapCurrent(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemoryZSwapCurrent", "t", calls.readers.t, options, done)
end

function read.MemoryAvailable(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemoryAvailable", "t", calls.readers.t, options, done)
end

function read.EffectiveMemoryMax(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "EffectiveMemoryMax", "t", calls.readers.t, options, done)
end

function read.EffectiveMemoryHigh(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "EffectiveMemoryHigh", "t", calls.readers.t, options, done)
end

function read.CPUUsageNSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CPUUsageNSec", "t", calls.readers.t, options, done)
end

function read.EffectiveCPUs(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "EffectiveCPUs", "ay", calls.readers.ay, options, done)
end

function read.EffectiveMemoryNodes(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "EffectiveMemoryNodes", "ay", calls.readers.ay, options, done)
end

function read.TasksCurrent(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TasksCurrent", "t", calls.readers.t, options, done)
end

function read.EffectiveTasksMax(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "EffectiveTasksMax", "t", calls.readers.t, options, done)
end

function read.IPIngressBytes(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IPIngressBytes", "t", calls.readers.t, options, done)
end

function read.IPIngressPackets(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IPIngressPackets", "t", calls.readers.t, options, done)
end

function read.IPEgressBytes(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IPEgressBytes", "t", calls.readers.t, options, done)
end

function read.IPEgressPackets(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IPEgressPackets", "t", calls.readers.t, options, done)
end

function read.IOReadBytes(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IOReadBytes", "t", calls.readers.t, options, done)
end

function read.IOReadOperations(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IOReadOperations", "t", calls.readers.t, options, done)
end

function read.IOWriteBytes(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IOWriteBytes", "t", calls.readers.t, options, done)
end

function read.IOWriteOperations(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IOWriteOperations", "t", calls.readers.t, options, done)
end

function read.OOMKills(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OOMKills", "t", calls.readers.t, options, done)
end

function read.ManagedOOMKills(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ManagedOOMKills", "t", calls.readers.t, options, done)
end

function read.Delegate(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Delegate", "b", calls.readers.b, options, done)
end

function read.DelegateControllers(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DelegateControllers", "as", reading.as, options, done)
end

function read.DelegateSubgroup(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DelegateSubgroup", "s", calls.readers.s, options, done)
end

function read.CPUWeight(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CPUWeight", "t", calls.readers.t, options, done)
end

function read.StartupCPUWeight(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StartupCPUWeight", "t", calls.readers.t, options, done)
end

function read.CPUQuotaPerSecUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CPUQuotaPerSecUSec", "t", calls.readers.t, options, done)
end

function read.CPUQuotaPeriodUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CPUQuotaPeriodUSec", "t", calls.readers.t, options, done)
end

function read.AllowedCPUs(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "AllowedCPUs", "ay", calls.readers.ay, options, done)
end

function read.StartupAllowedCPUs(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StartupAllowedCPUs", "ay", calls.readers.ay, options, done)
end

function read.AllowedMemoryNodes(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "AllowedMemoryNodes", "ay", calls.readers.ay, options, done)
end

function read.StartupAllowedMemoryNodes(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StartupAllowedMemoryNodes", "ay", calls.readers.ay, options, done)
end

function read.CPUSetPartition(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CPUSetPartition", "s", calls.readers.s, options, done)
end

function read.IOAccounting(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IOAccounting", "b", calls.readers.b, options, done)
end

function read.IOWeight(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IOWeight", "t", calls.readers.t, options, done)
end

function read.StartupIOWeight(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StartupIOWeight", "t", calls.readers.t, options, done)
end

function read.IODeviceWeight(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_st)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IODeviceWeight", "a(st)", reading.aSstE, options, done)
end

function read.IOReadBandwidthMax(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_st)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IOReadBandwidthMax", "a(st)", reading.aSstE, options, done)
end

function read.IOWriteBandwidthMax(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_st)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IOWriteBandwidthMax", "a(st)", reading.aSstE, options, done)
end

function read.IOReadIOPSMax(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_st)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IOReadIOPSMax", "a(st)", reading.aSstE, options, done)
end

function read.IOWriteIOPSMax(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_st)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IOWriteIOPSMax", "a(st)", reading.aSstE, options, done)
end

function read.IODeviceLatencyTargetUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_st)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IODeviceLatencyTargetUSec", "a(st)", reading.aSstE, options, done)
end

function read.MemoryAccounting(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemoryAccounting", "b", calls.readers.b, options, done)
end

function read.MemoryMin(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemoryMin", "t", calls.readers.t, options, done)
end

function read.MemoryLow(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemoryLow", "t", calls.readers.t, options, done)
end

function read.StartupMemoryLow(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StartupMemoryLow", "t", calls.readers.t, options, done)
end

function read.MemoryHigh(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemoryHigh", "t", calls.readers.t, options, done)
end

function read.StartupMemoryHigh(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StartupMemoryHigh", "t", calls.readers.t, options, done)
end

function read.MemoryMax(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemoryMax", "t", calls.readers.t, options, done)
end

function read.StartupMemoryMax(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StartupMemoryMax", "t", calls.readers.t, options, done)
end

function read.MemorySwapMax(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemorySwapMax", "t", calls.readers.t, options, done)
end

function read.StartupMemorySwapMax(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StartupMemorySwapMax", "t", calls.readers.t, options, done)
end

function read.MemoryZSwapMax(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemoryZSwapMax", "t", calls.readers.t, options, done)
end

function read.StartupMemoryZSwapMax(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StartupMemoryZSwapMax", "t", calls.readers.t, options, done)
end

function read.MemoryZSwapWriteback(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemoryZSwapWriteback", "b", calls.readers.b, options, done)
end

function read.DevicePolicy(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DevicePolicy", "s", calls.readers.s, options, done)
end

function read.DeviceAllow(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_ss)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DeviceAllow", "a(ss)", reading.aSssE, options, done)
end

function read.TasksAccounting(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TasksAccounting", "b", calls.readers.b, options, done)
end

function read.TasksMax(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TasksMax", "t", calls.readers.t, options, done)
end

function read.IPAccounting(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IPAccounting", "b", calls.readers.b, options, done)
end

function read.IPAddressAllow(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_iayu)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IPAddressAllow", "a(iayu)", reading.aSiayuE, options, done)
end

function read.IPAddressDeny(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_iayu)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IPAddressDeny", "a(iayu)", reading.aSiayuE, options, done)
end

function read.IPIngressFilterPath(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IPIngressFilterPath", "as", reading.as, options, done)
end

function read.IPEgressFilterPath(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IPEgressFilterPath", "as", reading.as, options, done)
end

function read.DisableControllers(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DisableControllers", "as", reading.as, options, done)
end

function read.ManagedOOMSwap(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ManagedOOMSwap", "s", calls.readers.s, options, done)
end

function read.ManagedOOMMemoryPressure(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ManagedOOMMemoryPressure", "s", calls.readers.s, options, done)
end

function read.ManagedOOMMemoryPressureLimit(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ManagedOOMMemoryPressureLimit", "u", calls.readers.u, options, done)
end

function read.ManagedOOMMemoryPressureDurationUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ManagedOOMMemoryPressureDurationUSec", "t", calls.readers.t, options, done)
end

function read.ManagedOOMPreference(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ManagedOOMPreference", "s", calls.readers.s, options, done)
end

function read.OOMRules(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OOMRules", "as", reading.as, options, done)
end

function read.BPFProgram(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_ss)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "BPFProgram", "a(ss)", reading.aSssE, options, done)
end

function read.SocketBindAllow(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_iiqq)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SocketBindAllow", "a(iiqq)", reading.aSiiqqE, options, done)
end

function read.SocketBindDeny(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_iiqq)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SocketBindDeny", "a(iiqq)", reading.aSiiqqE, options, done)
end

function read.RestrictNetworkInterfaces(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_bas), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RestrictNetworkInterfaces", "(bas)", reading.SbasE, options, done)
end

function read.BindNetworkInterface(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "BindNetworkInterface", "s", calls.readers.s, options, done)
end

function read.MemoryPressureWatch(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemoryPressureWatch", "s", calls.readers.s, options, done)
end

function read.MemoryPressureThresholdUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemoryPressureThresholdUSec", "t", calls.readers.t, options, done)
end

function read.CPUPressureWatch(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CPUPressureWatch", "s", calls.readers.s, options, done)
end

function read.CPUPressureThresholdUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CPUPressureThresholdUSec", "t", calls.readers.t, options, done)
end

function read.IOPressureWatch(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IOPressureWatch", "s", calls.readers.s, options, done)
end

function read.IOPressureThresholdUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IOPressureThresholdUSec", "t", calls.readers.t, options, done)
end

function read.NFTSet(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_iiss)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NFTSet", "a(iiss)", reading.aSiissE, options, done)
end

function read.CoredumpReceive(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CoredumpReceive", "b", calls.readers.b, options, done)
end

function read.Environment(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Environment", "as", reading.as, options, done)
end

function read.EnvironmentFiles(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_sb)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "EnvironmentFiles", "a(sb)", reading.aSsbE, options, done)
end

function read.PassEnvironment(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PassEnvironment", "as", reading.as, options, done)
end

function read.UnsetEnvironment(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UnsetEnvironment", "as", reading.as, options, done)
end

function read.UMask(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UMask", "u", calls.readers.u, options, done)
end

function read.LimitCPU(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitCPU", "t", calls.readers.t, options, done)
end

function read.LimitCPUSoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitCPUSoft", "t", calls.readers.t, options, done)
end

function read.LimitFSIZE(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitFSIZE", "t", calls.readers.t, options, done)
end

function read.LimitFSIZESoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitFSIZESoft", "t", calls.readers.t, options, done)
end

function read.LimitDATA(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitDATA", "t", calls.readers.t, options, done)
end

function read.LimitDATASoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitDATASoft", "t", calls.readers.t, options, done)
end

function read.LimitSTACK(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitSTACK", "t", calls.readers.t, options, done)
end

function read.LimitSTACKSoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitSTACKSoft", "t", calls.readers.t, options, done)
end

function read.LimitCORE(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitCORE", "t", calls.readers.t, options, done)
end

function read.LimitCORESoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitCORESoft", "t", calls.readers.t, options, done)
end

function read.LimitRSS(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitRSS", "t", calls.readers.t, options, done)
end

function read.LimitRSSSoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitRSSSoft", "t", calls.readers.t, options, done)
end

function read.LimitNOFILE(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitNOFILE", "t", calls.readers.t, options, done)
end

function read.LimitNOFILESoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitNOFILESoft", "t", calls.readers.t, options, done)
end

function read.LimitAS(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitAS", "t", calls.readers.t, options, done)
end

function read.LimitASSoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitASSoft", "t", calls.readers.t, options, done)
end

function read.LimitNPROC(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitNPROC", "t", calls.readers.t, options, done)
end

function read.LimitNPROCSoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitNPROCSoft", "t", calls.readers.t, options, done)
end

function read.LimitMEMLOCK(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitMEMLOCK", "t", calls.readers.t, options, done)
end

function read.LimitMEMLOCKSoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitMEMLOCKSoft", "t", calls.readers.t, options, done)
end

function read.LimitLOCKS(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitLOCKS", "t", calls.readers.t, options, done)
end

function read.LimitLOCKSSoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitLOCKSSoft", "t", calls.readers.t, options, done)
end

function read.LimitSIGPENDING(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitSIGPENDING", "t", calls.readers.t, options, done)
end

function read.LimitSIGPENDINGSoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitSIGPENDINGSoft", "t", calls.readers.t, options, done)
end

function read.LimitMSGQUEUE(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitMSGQUEUE", "t", calls.readers.t, options, done)
end

function read.LimitMSGQUEUESoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitMSGQUEUESoft", "t", calls.readers.t, options, done)
end

function read.LimitNICE(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitNICE", "t", calls.readers.t, options, done)
end

function read.LimitNICESoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitNICESoft", "t", calls.readers.t, options, done)
end

function read.LimitRTPRIO(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitRTPRIO", "t", calls.readers.t, options, done)
end

function read.LimitRTPRIOSoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitRTPRIOSoft", "t", calls.readers.t, options, done)
end

function read.LimitRTTIME(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitRTTIME", "t", calls.readers.t, options, done)
end

function read.LimitRTTIMESoft(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitRTTIMESoft", "t", calls.readers.t, options, done)
end

function read.WorkingDirectory(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "WorkingDirectory", "s", calls.readers.s, options, done)
end

function read.RootDirectory(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RootDirectory", "s", calls.readers.s, options, done)
end

function read.RootImage(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RootImage", "s", calls.readers.s, options, done)
end

function read.RootImageOptions(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_ss)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RootImageOptions", "a(ss)", reading.aSssE, options, done)
end

function read.RootHash(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RootHash", "ay", calls.readers.ay, options, done)
end

function read.RootHashPath(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RootHashPath", "s", calls.readers.s, options, done)
end

function read.RootHashSignature(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RootHashSignature", "ay", calls.readers.ay, options, done)
end

function read.RootHashSignaturePath(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RootHashSignaturePath", "s", calls.readers.s, options, done)
end

function read.RootVerity(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RootVerity", "s", calls.readers.s, options, done)
end

function read.RootEphemeral(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RootEphemeral", "b", calls.readers.b, options, done)
end

function read.RootMStack(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RootMStack", "s", calls.readers.s, options, done)
end

function read.ExtensionDirectories(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExtensionDirectories", "as", reading.as, options, done)
end

function read.ExtensionImages(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_sbaSssE)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExtensionImages", "a(sba(ss))", reading.aSsbaSssEE, options, done)
end

function read.MountImages(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_ssbaSssE)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MountImages", "a(ssba(ss))", reading.aSssbaSssEE, options, done)
end

function read.OOMScoreAdjust(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OOMScoreAdjust", "i", calls.readers.i, options, done)
end

function read.CoredumpFilter(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CoredumpFilter", "t", calls.readers.t, options, done)
end

function read.Nice(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Nice", "i", calls.readers.i, options, done)
end

function read.IOSchedulingClass(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IOSchedulingClass", "i", calls.readers.i, options, done)
end

function read.IOSchedulingPriority(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IOSchedulingPriority", "i", calls.readers.i, options, done)
end

function read.CPUSchedulingPolicy(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CPUSchedulingPolicy", "i", calls.readers.i, options, done)
end

function read.CPUSchedulingPriority(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CPUSchedulingPriority", "i", calls.readers.i, options, done)
end

function read.CPUAffinity(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CPUAffinity", "ay", calls.readers.ay, options, done)
end

function read.CPUAffinityFromNUMA(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CPUAffinityFromNUMA", "b", calls.readers.b, options, done)
end

function read.NUMAPolicy(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NUMAPolicy", "i", calls.readers.i, options, done)
end

function read.NUMAMask(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NUMAMask", "ay", calls.readers.ay, options, done)
end

function read.TimerSlackNSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TimerSlackNSec", "t", calls.readers.t, options, done)
end

function read.CPUSchedulingResetOnFork(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CPUSchedulingResetOnFork", "b", calls.readers.b, options, done)
end

function read.NonBlocking(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NonBlocking", "b", calls.readers.b, options, done)
end

function read.StandardInput(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StandardInput", "s", calls.readers.s, options, done)
end

function read.StandardInputFileDescriptorName(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StandardInputFileDescriptorName", "s", calls.readers.s, options, done)
end

function read.StandardInputData(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StandardInputData", "ay", calls.readers.ay, options, done)
end

function read.StandardOutput(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StandardOutput", "s", calls.readers.s, options, done)
end

function read.StandardOutputFileDescriptorName(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StandardOutputFileDescriptorName", "s", calls.readers.s, options, done)
end

function read.StandardError(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StandardError", "s", calls.readers.s, options, done)
end

function read.StandardErrorFileDescriptorName(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StandardErrorFileDescriptorName", "s", calls.readers.s, options, done)
end

function read.TTYPath(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TTYPath", "s", calls.readers.s, options, done)
end

function read.TTYReset(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TTYReset", "b", calls.readers.b, options, done)
end

function read.TTYVHangup(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TTYVHangup", "b", calls.readers.b, options, done)
end

function read.TTYVTDisallocate(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TTYVTDisallocate", "b", calls.readers.b, options, done)
end

function read.TTYRows(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TTYRows", "q", calls.readers.q, options, done)
end

function read.TTYColumns(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TTYColumns", "q", calls.readers.q, options, done)
end

function read.SyslogPriority(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SyslogPriority", "i", calls.readers.i, options, done)
end

function read.SyslogIdentifier(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SyslogIdentifier", "s", calls.readers.s, options, done)
end

function read.SyslogLevelPrefix(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SyslogLevelPrefix", "b", calls.readers.b, options, done)
end

function read.SyslogLevel(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SyslogLevel", "i", calls.readers.i, options, done)
end

function read.SyslogFacility(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SyslogFacility", "i", calls.readers.i, options, done)
end

function read.LogLevelMax(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LogLevelMax", "i", calls.readers.i, options, done)
end

function read.LogRateLimitIntervalUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LogRateLimitIntervalUSec", "t", calls.readers.t, options, done)
end

function read.LogRateLimitBurst(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LogRateLimitBurst", "u", calls.readers.u, options, done)
end

function read.LogExtraFields(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LogExtraFields", "aay", reading.aay, options, done)
end

function read.LogFilterPatterns(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_bs)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LogFilterPatterns", "a(bs)", reading.aSbsE, options, done)
end

function read.LogNamespace(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LogNamespace", "s", calls.readers.s, options, done)
end

function read.SecureBits(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SecureBits", "i", calls.readers.i, options, done)
end

function read.CapabilityBoundingSet(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CapabilityBoundingSet", "t", calls.readers.t, options, done)
end

function read.AmbientCapabilities(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "AmbientCapabilities", "t", calls.readers.t, options, done)
end

function read.User(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "User", "s", calls.readers.s, options, done)
end

function read.Group(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Group", "s", calls.readers.s, options, done)
end

function read.DynamicUser(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DynamicUser", "b", calls.readers.b, options, done)
end

function read.SetLoginEnvironment(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SetLoginEnvironment", "b", calls.readers.b, options, done)
end

function read.RemoveIPC(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RemoveIPC", "b", calls.readers.b, options, done)
end

function read.SetCredential(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_say)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SetCredential", "a(say)", reading.aSsayE, options, done)
end

function read.SetCredentialEncrypted(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_say)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SetCredentialEncrypted", "a(say)", reading.aSsayE, options, done)
end

function read.LoadCredential(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_ss)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LoadCredential", "a(ss)", reading.aSssE, options, done)
end

function read.LoadCredentialEncrypted(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_ss)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LoadCredentialEncrypted", "a(ss)", reading.aSssE, options, done)
end

function read.ImportCredential(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ImportCredential", "as", reading.as, options, done)
end

function read.ImportCredentialEx(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_ss)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ImportCredentialEx", "a(ss)", reading.aSssE, options, done)
end

function read.SupplementaryGroups(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SupplementaryGroups", "as", reading.as, options, done)
end

function read.PAMName(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PAMName", "s", calls.readers.s, options, done)
end

function read.ReadWritePaths(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ReadWritePaths", "as", reading.as, options, done)
end

function read.ReadOnlyPaths(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ReadOnlyPaths", "as", reading.as, options, done)
end

function read.InaccessiblePaths(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "InaccessiblePaths", "as", reading.as, options, done)
end

function read.ExecPaths(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExecPaths", "as", reading.as, options, done)
end

function read.NoExecPaths(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NoExecPaths", "as", reading.as, options, done)
end

function read.ExecSearchPath(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExecSearchPath", "as", reading.as, options, done)
end

function read.MountFlags(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MountFlags", "t", calls.readers.t, options, done)
end

function read.PrivateTmp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PrivateTmp", "b", calls.readers.b, options, done)
end

function read.PrivateTmpEx(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PrivateTmpEx", "s", calls.readers.s, options, done)
end

function read.PrivateDevices(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PrivateDevices", "b", calls.readers.b, options, done)
end

function read.ProtectClock(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ProtectClock", "b", calls.readers.b, options, done)
end

function read.ProtectKernelTunables(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ProtectKernelTunables", "b", calls.readers.b, options, done)
end

function read.ProtectKernelModules(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ProtectKernelModules", "b", calls.readers.b, options, done)
end

function read.ProtectKernelLogs(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ProtectKernelLogs", "b", calls.readers.b, options, done)
end

function read.ProtectControlGroups(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ProtectControlGroups", "b", calls.readers.b, options, done)
end

function read.ProtectControlGroupsEx(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ProtectControlGroupsEx", "s", calls.readers.s, options, done)
end

function read.PrivateNetwork(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PrivateNetwork", "b", calls.readers.b, options, done)
end

function read.PrivateUsers(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PrivateUsers", "b", calls.readers.b, options, done)
end

function read.PrivateUsersEx(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PrivateUsersEx", "s", calls.readers.s, options, done)
end

function read.PrivateMounts(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PrivateMounts", "b", calls.readers.b, options, done)
end

function read.PrivateIPC(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PrivateIPC", "b", calls.readers.b, options, done)
end

function read.PrivatePIDs(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PrivatePIDs", "s", calls.readers.s, options, done)
end

function read.ProtectHome(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ProtectHome", "s", calls.readers.s, options, done)
end

function read.ProtectSystem(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ProtectSystem", "s", calls.readers.s, options, done)
end

function read.SameProcessGroup(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SameProcessGroup", "b", calls.readers.b, options, done)
end

function read.UtmpIdentifier(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UtmpIdentifier", "s", calls.readers.s, options, done)
end

function read.UtmpMode(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UtmpMode", "s", calls.readers.s, options, done)
end

function read.SELinuxContext(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_bs), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SELinuxContext", "(bs)", reading.SbsE, options, done)
end

function read.AppArmorProfile(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_bs), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "AppArmorProfile", "(bs)", reading.SbsE, options, done)
end

function read.SmackProcessLabel(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_bs), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SmackProcessLabel", "(bs)", reading.SbsE, options, done)
end

function read.IgnoreSIGPIPE(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IgnoreSIGPIPE", "b", calls.readers.b, options, done)
end

function read.NoNewPrivileges(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NoNewPrivileges", "b", calls.readers.b, options, done)
end

function read.SystemCallFilter(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_bas), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SystemCallFilter", "(bas)", reading.SbasE, options, done)
end

function read.SystemCallArchitectures(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SystemCallArchitectures", "as", reading.as, options, done)
end

function read.SystemCallErrorNumber(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SystemCallErrorNumber", "i", calls.readers.i, options, done)
end

function read.SystemCallLog(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_bas), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SystemCallLog", "(bas)", reading.SbasE, options, done)
end

function read.Personality(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Personality", "s", calls.readers.s, options, done)
end

function read.LockPersonality(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LockPersonality", "b", calls.readers.b, options, done)
end

function read.RestrictAddressFamilies(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_bas), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RestrictAddressFamilies", "(bas)", reading.SbasE, options, done)
end

function read.RuntimeDirectorySymlink(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_sst)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RuntimeDirectorySymlink", "a(sst)", reading.aSsstE, options, done)
end

function read.RuntimeDirectoryPreserve(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RuntimeDirectoryPreserve", "s", calls.readers.s, options, done)
end

function read.RuntimeDirectoryMode(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RuntimeDirectoryMode", "u", calls.readers.u, options, done)
end

function read.RuntimeDirectory(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RuntimeDirectory", "as", reading.as, options, done)
end

function read.StateDirectorySymlink(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_sst)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StateDirectorySymlink", "a(sst)", reading.aSsstE, options, done)
end

function read.StateDirectoryMode(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StateDirectoryMode", "u", calls.readers.u, options, done)
end

function read.StateDirectoryAccounting(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StateDirectoryAccounting", "b", calls.readers.b, options, done)
end

function read.StateDirectoryQuota(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_tus), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StateDirectoryQuota", "(tus)", reading.StusE, options, done)
end

function read.StateDirectory(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StateDirectory", "as", reading.as, options, done)
end

function read.CacheDirectorySymlink(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_sst)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CacheDirectorySymlink", "a(sst)", reading.aSsstE, options, done)
end

function read.CacheDirectoryMode(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CacheDirectoryMode", "u", calls.readers.u, options, done)
end

function read.CacheDirectoryAccounting(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CacheDirectoryAccounting", "b", calls.readers.b, options, done)
end

function read.CacheDirectoryQuota(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_tus), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CacheDirectoryQuota", "(tus)", reading.StusE, options, done)
end

function read.CacheDirectory(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CacheDirectory", "as", reading.as, options, done)
end

function read.LogsDirectorySymlink(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_sst)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LogsDirectorySymlink", "a(sst)", reading.aSsstE, options, done)
end

function read.LogsDirectoryMode(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LogsDirectoryMode", "u", calls.readers.u, options, done)
end

function read.LogsDirectoryAccounting(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LogsDirectoryAccounting", "b", calls.readers.b, options, done)
end

function read.LogsDirectoryQuota(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_tus), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LogsDirectoryQuota", "(tus)", reading.StusE, options, done)
end

function read.LogsDirectory(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LogsDirectory", "as", reading.as, options, done)
end

function read.ConfigurationDirectoryMode(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ConfigurationDirectoryMode", "u", calls.readers.u, options, done)
end

function read.ConfigurationDirectory(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ConfigurationDirectory", "as", reading.as, options, done)
end

function read.TimeoutCleanUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TimeoutCleanUSec", "t", calls.readers.t, options, done)
end

function read.MemoryDenyWriteExecute(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemoryDenyWriteExecute", "b", calls.readers.b, options, done)
end

function read.RestrictRealtime(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RestrictRealtime", "b", calls.readers.b, options, done)
end

function read.RestrictSUIDSGID(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RestrictSUIDSGID", "b", calls.readers.b, options, done)
end

function read.RestrictNamespaces(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RestrictNamespaces", "t", calls.readers.t, options, done)
end

function read.DelegateNamespaces(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DelegateNamespaces", "t", calls.readers.t, options, done)
end

function read.RestrictFileSystems(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_bas), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RestrictFileSystems", "(bas)", reading.SbasE, options, done)
end

function read.BindPaths(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_ssbt)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "BindPaths", "a(ssbt)", reading.aSssbtE, options, done)
end

function read.BindReadOnlyPaths(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_ssbt)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "BindReadOnlyPaths", "a(ssbt)", reading.aSssbtE, options, done)
end

function read.TemporaryFileSystem(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_ss)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TemporaryFileSystem", "a(ss)", reading.aSssE, options, done)
end

function read.MountAPIVFS(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MountAPIVFS", "b", calls.readers.b, options, done)
end

function read.BindLogSockets(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "BindLogSockets", "b", calls.readers.b, options, done)
end

function read.KeyringMode(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "KeyringMode", "s", calls.readers.s, options, done)
end

function read.ProtectProc(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ProtectProc", "s", calls.readers.s, options, done)
end

function read.ProcSubset(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ProcSubset", "s", calls.readers.s, options, done)
end

function read.ProtectHostname(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ProtectHostname", "b", calls.readers.b, options, done)
end

function read.ProtectHostnameEx(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_ss), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ProtectHostnameEx", "(ss)", reading.SssE, options, done)
end

function read.PrivateBPF(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PrivateBPF", "s", calls.readers.s, options, done)
end

function read.BPFDelegateCommands(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "BPFDelegateCommands", "s", calls.readers.s, options, done)
end

function read.BPFDelegateMaps(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "BPFDelegateMaps", "s", calls.readers.s, options, done)
end

function read.BPFDelegatePrograms(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "BPFDelegatePrograms", "s", calls.readers.s, options, done)
end

function read.BPFDelegateAttachments(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "BPFDelegateAttachments", "s", calls.readers.s, options, done)
end

function read.MemoryKSM(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemoryKSM", "b", calls.readers.b, options, done)
end

function read.MemoryTHP(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MemoryTHP", "s", calls.readers.s, options, done)
end

function read.UserNamespacePath(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UserNamespacePath", "s", calls.readers.s, options, done)
end

function read.NetworkNamespacePath(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NetworkNamespacePath", "s", calls.readers.s, options, done)
end

function read.IPCNamespacePath(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IPCNamespacePath", "s", calls.readers.s, options, done)
end

function read.RootImagePolicy(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RootImagePolicy", "s", calls.readers.s, options, done)
end

function read.MountImagePolicy(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MountImagePolicy", "s", calls.readers.s, options, done)
end

function read.ExtensionImagePolicy(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExtensionImagePolicy", "s", calls.readers.s, options, done)
end

function read.StateDirectoryQuotaUsage(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_tt), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StateDirectoryQuotaUsage", "(tt)", reading.SttE, options, done)
end

function read.CacheDirectoryQuotaUsage(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_tt), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CacheDirectoryQuotaUsage", "(tt)", reading.SttE, options, done)
end

function read.LogsDirectoryQuotaUsage(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_tt), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LogsDirectoryQuotaUsage", "(tt)", reading.SttE, options, done)
end

function read.KillMode(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "KillMode", "s", calls.readers.s, options, done)
end

function read.KillSignal(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "KillSignal", "i", calls.readers.i, options, done)
end

function read.RestartKillSignal(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RestartKillSignal", "i", calls.readers.i, options, done)
end

function read.FinalKillSignal(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "FinalKillSignal", "i", calls.readers.i, options, done)
end

function read.SendSIGKILL(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SendSIGKILL", "b", calls.readers.b, options, done)
end

function read.SendSIGHUP(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SendSIGHUP", "b", calls.readers.b, options, done)
end

function read.WatchdogSignal(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "WatchdogSignal", "i", calls.readers.i, options, done)
end

local ROWS = {
	["Type"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Type = from:s()
	end },
	["ExitType"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExitType = from:s()
	end },
	["Restart"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Restart = from:s()
	end },
	["RestartMode"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RestartMode = from:s()
	end },
	["PIDFile"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PIDFile = from:s()
	end },
	["NotifyAccess"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NotifyAccess = from:s()
	end },
	["RestartUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RestartUSec = from:t()
	end },
	["RestartSteps"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RestartSteps = from:u()
	end },
	["RestartMaxDelayUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RestartMaxDelayUSec = from:t()
	end },
	["RestartRandomizedDelayUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RestartRandomizedDelayUSec = from:t()
	end },
	["RestartUSecNext"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RestartUSecNext = from:t()
	end },
	["TimeoutStartUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TimeoutStartUSec = from:t()
	end },
	["TimeoutStopUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TimeoutStopUSec = from:t()
	end },
	["TimeoutAbortUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TimeoutAbortUSec = from:t()
	end },
	["TimeoutStartFailureMode"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TimeoutStartFailureMode = from:s()
	end },
	["TimeoutStopFailureMode"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TimeoutStopFailureMode = from:s()
	end },
	["RuntimeMaxUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RuntimeMaxUSec = from:t()
	end },
	["RuntimeRandomizedExtraUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RuntimeRandomizedExtraUSec = from:t()
	end },
	["WatchdogUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.WatchdogUSec = from:t()
	end },
	["WatchdogTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.WatchdogTimestamp = from:t()
	end },
	["WatchdogTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.WatchdogTimestampMonotonic = from:t()
	end },
	["RootDirectoryStartOnly"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RootDirectoryStartOnly = from:b()
	end },
	["RemainAfterExit"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RemainAfterExit = from:b()
	end },
	["GuessMainPID"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.GuessMainPID = from:b()
	end },
	["RestartPreventExitStatus"] = { signature = "(aiai)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RestartPreventExitStatus = reading.SaiaiE(from)
	end },
	["RestartForceExitStatus"] = { signature = "(aiai)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RestartForceExitStatus = reading.SaiaiE(from)
	end },
	["SuccessExitStatus"] = { signature = "(aiai)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SuccessExitStatus = reading.SaiaiE(from)
	end },
	["MainPID"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MainPID = from:u()
	end },
	["ControlPID"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ControlPID = from:u()
	end },
	["BusName"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.BusName = from:s()
	end },
	["FileDescriptorStoreMax"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.FileDescriptorStoreMax = from:u()
	end },
	["NFileDescriptorStore"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NFileDescriptorStore = from:u()
	end },
	["FileDescriptorStorePreserve"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.FileDescriptorStorePreserve = from:s()
	end },
	["LUOSession"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LUOSession = reading.as(from)
	end },
	["StatusText"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StatusText = from:s()
	end },
	["StatusErrno"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StatusErrno = from:i()
	end },
	["StatusBusError"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StatusBusError = from:s()
	end },
	["StatusVarlinkError"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StatusVarlinkError = from:s()
	end },
	["Result"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Result = from:s()
	end },
	["ReloadResult"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ReloadResult = from:s()
	end },
	["CleanResult"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CleanResult = from:s()
	end },
	["LiveMountResult"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LiveMountResult = from:s()
	end },
	["USBFunctionDescriptors"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.USBFunctionDescriptors = from:s()
	end },
	["USBFunctionStrings"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.USBFunctionStrings = from:s()
	end },
	["UID"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UID = from:u()
	end },
	["GID"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.GID = from:u()
	end },
	["NRestarts"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NRestarts = from:u()
	end },
	["OOMPolicy"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OOMPolicy = from:s()
	end },
	["OpenFile"] = { signature = "a(sst)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OpenFile = reading.aSsstE(from)
	end },
	["ExtraFileDescriptorNames"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExtraFileDescriptorNames = reading.as(from)
	end },
	["ReloadSignal"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ReloadSignal = from:i()
	end },
	["RefreshOnReload"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RefreshOnReload = reading.as(from)
	end },
	["ExecMainStartTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExecMainStartTimestamp = from:t()
	end },
	["ExecMainStartTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExecMainStartTimestampMonotonic = from:t()
	end },
	["ExecMainExitTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExecMainExitTimestamp = from:t()
	end },
	["ExecMainExitTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExecMainExitTimestampMonotonic = from:t()
	end },
	["ExecMainHandoffTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExecMainHandoffTimestamp = from:t()
	end },
	["ExecMainHandoffTimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExecMainHandoffTimestampMonotonic = from:t()
	end },
	["ExecMainPID"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExecMainPID = from:u()
	end },
	["ExecMainCode"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExecMainCode = from:i()
	end },
	["ExecMainStatus"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExecMainStatus = from:i()
	end },
	["ExecCondition"] = { signature = "a(sasbttttuii)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExecCondition = reading.aSsasbttttuiiE(from)
	end },
	["ExecConditionEx"] = { signature = "a(sasasttttuii)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExecConditionEx = reading.aSsasasttttuiiE(from)
	end },
	["ExecStartPre"] = { signature = "a(sasbttttuii)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExecStartPre = reading.aSsasbttttuiiE(from)
	end },
	["ExecStartPreEx"] = { signature = "a(sasasttttuii)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExecStartPreEx = reading.aSsasasttttuiiE(from)
	end },
	["ExecStart"] = { signature = "a(sasbttttuii)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExecStart = reading.aSsasbttttuiiE(from)
	end },
	["ExecStartEx"] = { signature = "a(sasasttttuii)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExecStartEx = reading.aSsasasttttuiiE(from)
	end },
	["ExecStartPost"] = { signature = "a(sasbttttuii)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExecStartPost = reading.aSsasbttttuiiE(from)
	end },
	["ExecStartPostEx"] = { signature = "a(sasasttttuii)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExecStartPostEx = reading.aSsasasttttuiiE(from)
	end },
	["ExecReload"] = { signature = "a(sasbttttuii)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExecReload = reading.aSsasbttttuiiE(from)
	end },
	["ExecReloadEx"] = { signature = "a(sasasttttuii)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExecReloadEx = reading.aSsasasttttuiiE(from)
	end },
	["ExecReloadPost"] = { signature = "a(sasbttttuii)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExecReloadPost = reading.aSsasbttttuiiE(from)
	end },
	["ExecReloadPostEx"] = { signature = "a(sasasttttuii)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExecReloadPostEx = reading.aSsasasttttuiiE(from)
	end },
	["ExecStop"] = { signature = "a(sasbttttuii)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExecStop = reading.aSsasbttttuiiE(from)
	end },
	["ExecStopEx"] = { signature = "a(sasasttttuii)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExecStopEx = reading.aSsasasttttuiiE(from)
	end },
	["ExecStopPost"] = { signature = "a(sasbttttuii)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExecStopPost = reading.aSsasbttttuiiE(from)
	end },
	["ExecStopPostEx"] = { signature = "a(sasasttttuii)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExecStopPostEx = reading.aSsasasttttuiiE(from)
	end },
	["Slice"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Slice = from:s()
	end },
	["ControlGroup"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ControlGroup = from:s()
	end },
	["ControlGroupId"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ControlGroupId = from:t()
	end },
	["MemoryCurrent"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemoryCurrent = from:t()
	end },
	["MemoryPeak"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemoryPeak = from:t()
	end },
	["MemorySwapCurrent"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemorySwapCurrent = from:t()
	end },
	["MemorySwapPeak"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemorySwapPeak = from:t()
	end },
	["MemoryZSwapCurrent"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemoryZSwapCurrent = from:t()
	end },
	["MemoryAvailable"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemoryAvailable = from:t()
	end },
	["EffectiveMemoryMax"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.EffectiveMemoryMax = from:t()
	end },
	["EffectiveMemoryHigh"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.EffectiveMemoryHigh = from:t()
	end },
	["CPUUsageNSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CPUUsageNSec = from:t()
	end },
	["EffectiveCPUs"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.EffectiveCPUs = from:ay()
	end },
	["EffectiveMemoryNodes"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.EffectiveMemoryNodes = from:ay()
	end },
	["TasksCurrent"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TasksCurrent = from:t()
	end },
	["EffectiveTasksMax"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.EffectiveTasksMax = from:t()
	end },
	["IPIngressBytes"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IPIngressBytes = from:t()
	end },
	["IPIngressPackets"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IPIngressPackets = from:t()
	end },
	["IPEgressBytes"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IPEgressBytes = from:t()
	end },
	["IPEgressPackets"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IPEgressPackets = from:t()
	end },
	["IOReadBytes"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IOReadBytes = from:t()
	end },
	["IOReadOperations"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IOReadOperations = from:t()
	end },
	["IOWriteBytes"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IOWriteBytes = from:t()
	end },
	["IOWriteOperations"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IOWriteOperations = from:t()
	end },
	["OOMKills"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OOMKills = from:t()
	end },
	["ManagedOOMKills"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ManagedOOMKills = from:t()
	end },
	["Delegate"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Delegate = from:b()
	end },
	["DelegateControllers"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DelegateControllers = reading.as(from)
	end },
	["DelegateSubgroup"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DelegateSubgroup = from:s()
	end },
	["CPUWeight"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CPUWeight = from:t()
	end },
	["StartupCPUWeight"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StartupCPUWeight = from:t()
	end },
	["CPUQuotaPerSecUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CPUQuotaPerSecUSec = from:t()
	end },
	["CPUQuotaPeriodUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CPUQuotaPeriodUSec = from:t()
	end },
	["AllowedCPUs"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.AllowedCPUs = from:ay()
	end },
	["StartupAllowedCPUs"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StartupAllowedCPUs = from:ay()
	end },
	["AllowedMemoryNodes"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.AllowedMemoryNodes = from:ay()
	end },
	["StartupAllowedMemoryNodes"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StartupAllowedMemoryNodes = from:ay()
	end },
	["CPUSetPartition"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CPUSetPartition = from:s()
	end },
	["IOAccounting"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IOAccounting = from:b()
	end },
	["IOWeight"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IOWeight = from:t()
	end },
	["StartupIOWeight"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StartupIOWeight = from:t()
	end },
	["IODeviceWeight"] = { signature = "a(st)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IODeviceWeight = reading.aSstE(from)
	end },
	["IOReadBandwidthMax"] = { signature = "a(st)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IOReadBandwidthMax = reading.aSstE(from)
	end },
	["IOWriteBandwidthMax"] = { signature = "a(st)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IOWriteBandwidthMax = reading.aSstE(from)
	end },
	["IOReadIOPSMax"] = { signature = "a(st)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IOReadIOPSMax = reading.aSstE(from)
	end },
	["IOWriteIOPSMax"] = { signature = "a(st)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IOWriteIOPSMax = reading.aSstE(from)
	end },
	["IODeviceLatencyTargetUSec"] = { signature = "a(st)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IODeviceLatencyTargetUSec = reading.aSstE(from)
	end },
	["MemoryAccounting"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemoryAccounting = from:b()
	end },
	["MemoryMin"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemoryMin = from:t()
	end },
	["MemoryLow"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemoryLow = from:t()
	end },
	["StartupMemoryLow"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StartupMemoryLow = from:t()
	end },
	["MemoryHigh"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemoryHigh = from:t()
	end },
	["StartupMemoryHigh"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StartupMemoryHigh = from:t()
	end },
	["MemoryMax"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemoryMax = from:t()
	end },
	["StartupMemoryMax"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StartupMemoryMax = from:t()
	end },
	["MemorySwapMax"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemorySwapMax = from:t()
	end },
	["StartupMemorySwapMax"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StartupMemorySwapMax = from:t()
	end },
	["MemoryZSwapMax"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemoryZSwapMax = from:t()
	end },
	["StartupMemoryZSwapMax"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StartupMemoryZSwapMax = from:t()
	end },
	["MemoryZSwapWriteback"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemoryZSwapWriteback = from:b()
	end },
	["DevicePolicy"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DevicePolicy = from:s()
	end },
	["DeviceAllow"] = { signature = "a(ss)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DeviceAllow = reading.aSssE(from)
	end },
	["TasksAccounting"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TasksAccounting = from:b()
	end },
	["TasksMax"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TasksMax = from:t()
	end },
	["IPAccounting"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IPAccounting = from:b()
	end },
	["IPAddressAllow"] = { signature = "a(iayu)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IPAddressAllow = reading.aSiayuE(from)
	end },
	["IPAddressDeny"] = { signature = "a(iayu)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IPAddressDeny = reading.aSiayuE(from)
	end },
	["IPIngressFilterPath"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IPIngressFilterPath = reading.as(from)
	end },
	["IPEgressFilterPath"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IPEgressFilterPath = reading.as(from)
	end },
	["DisableControllers"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DisableControllers = reading.as(from)
	end },
	["ManagedOOMSwap"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ManagedOOMSwap = from:s()
	end },
	["ManagedOOMMemoryPressure"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ManagedOOMMemoryPressure = from:s()
	end },
	["ManagedOOMMemoryPressureLimit"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ManagedOOMMemoryPressureLimit = from:u()
	end },
	["ManagedOOMMemoryPressureDurationUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ManagedOOMMemoryPressureDurationUSec = from:t()
	end },
	["ManagedOOMPreference"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ManagedOOMPreference = from:s()
	end },
	["OOMRules"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OOMRules = reading.as(from)
	end },
	["BPFProgram"] = { signature = "a(ss)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.BPFProgram = reading.aSssE(from)
	end },
	["SocketBindAllow"] = { signature = "a(iiqq)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SocketBindAllow = reading.aSiiqqE(from)
	end },
	["SocketBindDeny"] = { signature = "a(iiqq)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SocketBindDeny = reading.aSiiqqE(from)
	end },
	["RestrictNetworkInterfaces"] = { signature = "(bas)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RestrictNetworkInterfaces = reading.SbasE(from)
	end },
	["BindNetworkInterface"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.BindNetworkInterface = from:s()
	end },
	["MemoryPressureWatch"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemoryPressureWatch = from:s()
	end },
	["MemoryPressureThresholdUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemoryPressureThresholdUSec = from:t()
	end },
	["CPUPressureWatch"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CPUPressureWatch = from:s()
	end },
	["CPUPressureThresholdUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CPUPressureThresholdUSec = from:t()
	end },
	["IOPressureWatch"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IOPressureWatch = from:s()
	end },
	["IOPressureThresholdUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IOPressureThresholdUSec = from:t()
	end },
	["NFTSet"] = { signature = "a(iiss)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NFTSet = reading.aSiissE(from)
	end },
	["CoredumpReceive"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CoredumpReceive = from:b()
	end },
	["Environment"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Environment = reading.as(from)
	end },
	["EnvironmentFiles"] = { signature = "a(sb)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.EnvironmentFiles = reading.aSsbE(from)
	end },
	["PassEnvironment"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PassEnvironment = reading.as(from)
	end },
	["UnsetEnvironment"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UnsetEnvironment = reading.as(from)
	end },
	["UMask"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UMask = from:u()
	end },
	["LimitCPU"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitCPU = from:t()
	end },
	["LimitCPUSoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitCPUSoft = from:t()
	end },
	["LimitFSIZE"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitFSIZE = from:t()
	end },
	["LimitFSIZESoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitFSIZESoft = from:t()
	end },
	["LimitDATA"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitDATA = from:t()
	end },
	["LimitDATASoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitDATASoft = from:t()
	end },
	["LimitSTACK"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitSTACK = from:t()
	end },
	["LimitSTACKSoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitSTACKSoft = from:t()
	end },
	["LimitCORE"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitCORE = from:t()
	end },
	["LimitCORESoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitCORESoft = from:t()
	end },
	["LimitRSS"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitRSS = from:t()
	end },
	["LimitRSSSoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitRSSSoft = from:t()
	end },
	["LimitNOFILE"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitNOFILE = from:t()
	end },
	["LimitNOFILESoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitNOFILESoft = from:t()
	end },
	["LimitAS"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitAS = from:t()
	end },
	["LimitASSoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitASSoft = from:t()
	end },
	["LimitNPROC"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitNPROC = from:t()
	end },
	["LimitNPROCSoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitNPROCSoft = from:t()
	end },
	["LimitMEMLOCK"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitMEMLOCK = from:t()
	end },
	["LimitMEMLOCKSoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitMEMLOCKSoft = from:t()
	end },
	["LimitLOCKS"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitLOCKS = from:t()
	end },
	["LimitLOCKSSoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitLOCKSSoft = from:t()
	end },
	["LimitSIGPENDING"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitSIGPENDING = from:t()
	end },
	["LimitSIGPENDINGSoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitSIGPENDINGSoft = from:t()
	end },
	["LimitMSGQUEUE"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitMSGQUEUE = from:t()
	end },
	["LimitMSGQUEUESoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitMSGQUEUESoft = from:t()
	end },
	["LimitNICE"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitNICE = from:t()
	end },
	["LimitNICESoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitNICESoft = from:t()
	end },
	["LimitRTPRIO"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitRTPRIO = from:t()
	end },
	["LimitRTPRIOSoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitRTPRIOSoft = from:t()
	end },
	["LimitRTTIME"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitRTTIME = from:t()
	end },
	["LimitRTTIMESoft"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitRTTIMESoft = from:t()
	end },
	["WorkingDirectory"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.WorkingDirectory = from:s()
	end },
	["RootDirectory"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RootDirectory = from:s()
	end },
	["RootImage"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RootImage = from:s()
	end },
	["RootImageOptions"] = { signature = "a(ss)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RootImageOptions = reading.aSssE(from)
	end },
	["RootHash"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RootHash = from:ay()
	end },
	["RootHashPath"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RootHashPath = from:s()
	end },
	["RootHashSignature"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RootHashSignature = from:ay()
	end },
	["RootHashSignaturePath"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RootHashSignaturePath = from:s()
	end },
	["RootVerity"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RootVerity = from:s()
	end },
	["RootEphemeral"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RootEphemeral = from:b()
	end },
	["RootMStack"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RootMStack = from:s()
	end },
	["ExtensionDirectories"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExtensionDirectories = reading.as(from)
	end },
	["ExtensionImages"] = { signature = "a(sba(ss))", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExtensionImages = reading.aSsbaSssEE(from)
	end },
	["MountImages"] = { signature = "a(ssba(ss))", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MountImages = reading.aSssbaSssEE(from)
	end },
	["OOMScoreAdjust"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OOMScoreAdjust = from:i()
	end },
	["CoredumpFilter"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CoredumpFilter = from:t()
	end },
	["Nice"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Nice = from:i()
	end },
	["IOSchedulingClass"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IOSchedulingClass = from:i()
	end },
	["IOSchedulingPriority"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IOSchedulingPriority = from:i()
	end },
	["CPUSchedulingPolicy"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CPUSchedulingPolicy = from:i()
	end },
	["CPUSchedulingPriority"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CPUSchedulingPriority = from:i()
	end },
	["CPUAffinity"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CPUAffinity = from:ay()
	end },
	["CPUAffinityFromNUMA"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CPUAffinityFromNUMA = from:b()
	end },
	["NUMAPolicy"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NUMAPolicy = from:i()
	end },
	["NUMAMask"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NUMAMask = from:ay()
	end },
	["TimerSlackNSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TimerSlackNSec = from:t()
	end },
	["CPUSchedulingResetOnFork"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CPUSchedulingResetOnFork = from:b()
	end },
	["NonBlocking"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NonBlocking = from:b()
	end },
	["StandardInput"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StandardInput = from:s()
	end },
	["StandardInputFileDescriptorName"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StandardInputFileDescriptorName = from:s()
	end },
	["StandardInputData"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StandardInputData = from:ay()
	end },
	["StandardOutput"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StandardOutput = from:s()
	end },
	["StandardOutputFileDescriptorName"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StandardOutputFileDescriptorName = from:s()
	end },
	["StandardError"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StandardError = from:s()
	end },
	["StandardErrorFileDescriptorName"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StandardErrorFileDescriptorName = from:s()
	end },
	["TTYPath"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TTYPath = from:s()
	end },
	["TTYReset"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TTYReset = from:b()
	end },
	["TTYVHangup"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TTYVHangup = from:b()
	end },
	["TTYVTDisallocate"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TTYVTDisallocate = from:b()
	end },
	["TTYRows"] = { signature = "q", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TTYRows = from:q()
	end },
	["TTYColumns"] = { signature = "q", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TTYColumns = from:q()
	end },
	["SyslogPriority"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SyslogPriority = from:i()
	end },
	["SyslogIdentifier"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SyslogIdentifier = from:s()
	end },
	["SyslogLevelPrefix"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SyslogLevelPrefix = from:b()
	end },
	["SyslogLevel"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SyslogLevel = from:i()
	end },
	["SyslogFacility"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SyslogFacility = from:i()
	end },
	["LogLevelMax"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LogLevelMax = from:i()
	end },
	["LogRateLimitIntervalUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LogRateLimitIntervalUSec = from:t()
	end },
	["LogRateLimitBurst"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LogRateLimitBurst = from:u()
	end },
	["LogExtraFields"] = { signature = "aay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LogExtraFields = reading.aay(from)
	end },
	["LogFilterPatterns"] = { signature = "a(bs)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LogFilterPatterns = reading.aSbsE(from)
	end },
	["LogNamespace"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LogNamespace = from:s()
	end },
	["SecureBits"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SecureBits = from:i()
	end },
	["CapabilityBoundingSet"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CapabilityBoundingSet = from:t()
	end },
	["AmbientCapabilities"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.AmbientCapabilities = from:t()
	end },
	["User"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.User = from:s()
	end },
	["Group"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Group = from:s()
	end },
	["DynamicUser"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DynamicUser = from:b()
	end },
	["SetLoginEnvironment"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SetLoginEnvironment = from:b()
	end },
	["RemoveIPC"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RemoveIPC = from:b()
	end },
	["SetCredential"] = { signature = "a(say)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SetCredential = reading.aSsayE(from)
	end },
	["SetCredentialEncrypted"] = { signature = "a(say)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SetCredentialEncrypted = reading.aSsayE(from)
	end },
	["LoadCredential"] = { signature = "a(ss)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LoadCredential = reading.aSssE(from)
	end },
	["LoadCredentialEncrypted"] = { signature = "a(ss)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LoadCredentialEncrypted = reading.aSssE(from)
	end },
	["ImportCredential"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ImportCredential = reading.as(from)
	end },
	["ImportCredentialEx"] = { signature = "a(ss)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ImportCredentialEx = reading.aSssE(from)
	end },
	["SupplementaryGroups"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SupplementaryGroups = reading.as(from)
	end },
	["PAMName"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PAMName = from:s()
	end },
	["ReadWritePaths"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ReadWritePaths = reading.as(from)
	end },
	["ReadOnlyPaths"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ReadOnlyPaths = reading.as(from)
	end },
	["InaccessiblePaths"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.InaccessiblePaths = reading.as(from)
	end },
	["ExecPaths"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExecPaths = reading.as(from)
	end },
	["NoExecPaths"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NoExecPaths = reading.as(from)
	end },
	["ExecSearchPath"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExecSearchPath = reading.as(from)
	end },
	["MountFlags"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MountFlags = from:t()
	end },
	["PrivateTmp"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PrivateTmp = from:b()
	end },
	["PrivateTmpEx"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PrivateTmpEx = from:s()
	end },
	["PrivateDevices"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PrivateDevices = from:b()
	end },
	["ProtectClock"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ProtectClock = from:b()
	end },
	["ProtectKernelTunables"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ProtectKernelTunables = from:b()
	end },
	["ProtectKernelModules"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ProtectKernelModules = from:b()
	end },
	["ProtectKernelLogs"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ProtectKernelLogs = from:b()
	end },
	["ProtectControlGroups"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ProtectControlGroups = from:b()
	end },
	["ProtectControlGroupsEx"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ProtectControlGroupsEx = from:s()
	end },
	["PrivateNetwork"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PrivateNetwork = from:b()
	end },
	["PrivateUsers"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PrivateUsers = from:b()
	end },
	["PrivateUsersEx"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PrivateUsersEx = from:s()
	end },
	["PrivateMounts"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PrivateMounts = from:b()
	end },
	["PrivateIPC"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PrivateIPC = from:b()
	end },
	["PrivatePIDs"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PrivatePIDs = from:s()
	end },
	["ProtectHome"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ProtectHome = from:s()
	end },
	["ProtectSystem"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ProtectSystem = from:s()
	end },
	["SameProcessGroup"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SameProcessGroup = from:b()
	end },
	["UtmpIdentifier"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UtmpIdentifier = from:s()
	end },
	["UtmpMode"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UtmpMode = from:s()
	end },
	["SELinuxContext"] = { signature = "(bs)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SELinuxContext = reading.SbsE(from)
	end },
	["AppArmorProfile"] = { signature = "(bs)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.AppArmorProfile = reading.SbsE(from)
	end },
	["SmackProcessLabel"] = { signature = "(bs)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SmackProcessLabel = reading.SbsE(from)
	end },
	["IgnoreSIGPIPE"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IgnoreSIGPIPE = from:b()
	end },
	["NoNewPrivileges"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NoNewPrivileges = from:b()
	end },
	["SystemCallFilter"] = { signature = "(bas)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SystemCallFilter = reading.SbasE(from)
	end },
	["SystemCallArchitectures"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SystemCallArchitectures = reading.as(from)
	end },
	["SystemCallErrorNumber"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SystemCallErrorNumber = from:i()
	end },
	["SystemCallLog"] = { signature = "(bas)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SystemCallLog = reading.SbasE(from)
	end },
	["Personality"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Personality = from:s()
	end },
	["LockPersonality"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LockPersonality = from:b()
	end },
	["RestrictAddressFamilies"] = { signature = "(bas)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RestrictAddressFamilies = reading.SbasE(from)
	end },
	["RuntimeDirectorySymlink"] = { signature = "a(sst)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RuntimeDirectorySymlink = reading.aSsstE(from)
	end },
	["RuntimeDirectoryPreserve"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RuntimeDirectoryPreserve = from:s()
	end },
	["RuntimeDirectoryMode"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RuntimeDirectoryMode = from:u()
	end },
	["RuntimeDirectory"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RuntimeDirectory = reading.as(from)
	end },
	["StateDirectorySymlink"] = { signature = "a(sst)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StateDirectorySymlink = reading.aSsstE(from)
	end },
	["StateDirectoryMode"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StateDirectoryMode = from:u()
	end },
	["StateDirectoryAccounting"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StateDirectoryAccounting = from:b()
	end },
	["StateDirectoryQuota"] = { signature = "(tus)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StateDirectoryQuota = reading.StusE(from)
	end },
	["StateDirectory"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StateDirectory = reading.as(from)
	end },
	["CacheDirectorySymlink"] = { signature = "a(sst)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CacheDirectorySymlink = reading.aSsstE(from)
	end },
	["CacheDirectoryMode"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CacheDirectoryMode = from:u()
	end },
	["CacheDirectoryAccounting"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CacheDirectoryAccounting = from:b()
	end },
	["CacheDirectoryQuota"] = { signature = "(tus)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CacheDirectoryQuota = reading.StusE(from)
	end },
	["CacheDirectory"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CacheDirectory = reading.as(from)
	end },
	["LogsDirectorySymlink"] = { signature = "a(sst)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LogsDirectorySymlink = reading.aSsstE(from)
	end },
	["LogsDirectoryMode"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LogsDirectoryMode = from:u()
	end },
	["LogsDirectoryAccounting"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LogsDirectoryAccounting = from:b()
	end },
	["LogsDirectoryQuota"] = { signature = "(tus)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LogsDirectoryQuota = reading.StusE(from)
	end },
	["LogsDirectory"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LogsDirectory = reading.as(from)
	end },
	["ConfigurationDirectoryMode"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ConfigurationDirectoryMode = from:u()
	end },
	["ConfigurationDirectory"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ConfigurationDirectory = reading.as(from)
	end },
	["TimeoutCleanUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TimeoutCleanUSec = from:t()
	end },
	["MemoryDenyWriteExecute"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemoryDenyWriteExecute = from:b()
	end },
	["RestrictRealtime"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RestrictRealtime = from:b()
	end },
	["RestrictSUIDSGID"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RestrictSUIDSGID = from:b()
	end },
	["RestrictNamespaces"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RestrictNamespaces = from:t()
	end },
	["DelegateNamespaces"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DelegateNamespaces = from:t()
	end },
	["RestrictFileSystems"] = { signature = "(bas)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RestrictFileSystems = reading.SbasE(from)
	end },
	["BindPaths"] = { signature = "a(ssbt)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.BindPaths = reading.aSssbtE(from)
	end },
	["BindReadOnlyPaths"] = { signature = "a(ssbt)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.BindReadOnlyPaths = reading.aSssbtE(from)
	end },
	["TemporaryFileSystem"] = { signature = "a(ss)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TemporaryFileSystem = reading.aSssE(from)
	end },
	["MountAPIVFS"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MountAPIVFS = from:b()
	end },
	["BindLogSockets"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.BindLogSockets = from:b()
	end },
	["KeyringMode"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.KeyringMode = from:s()
	end },
	["ProtectProc"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ProtectProc = from:s()
	end },
	["ProcSubset"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ProcSubset = from:s()
	end },
	["ProtectHostname"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ProtectHostname = from:b()
	end },
	["ProtectHostnameEx"] = { signature = "(ss)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ProtectHostnameEx = reading.SssE(from)
	end },
	["PrivateBPF"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PrivateBPF = from:s()
	end },
	["BPFDelegateCommands"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.BPFDelegateCommands = from:s()
	end },
	["BPFDelegateMaps"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.BPFDelegateMaps = from:s()
	end },
	["BPFDelegatePrograms"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.BPFDelegatePrograms = from:s()
	end },
	["BPFDelegateAttachments"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.BPFDelegateAttachments = from:s()
	end },
	["MemoryKSM"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemoryKSM = from:b()
	end },
	["MemoryTHP"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MemoryTHP = from:s()
	end },
	["UserNamespacePath"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UserNamespacePath = from:s()
	end },
	["NetworkNamespacePath"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NetworkNamespacePath = from:s()
	end },
	["IPCNamespacePath"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IPCNamespacePath = from:s()
	end },
	["RootImagePolicy"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RootImagePolicy = from:s()
	end },
	["MountImagePolicy"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MountImagePolicy = from:s()
	end },
	["ExtensionImagePolicy"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExtensionImagePolicy = from:s()
	end },
	["StateDirectoryQuotaUsage"] = { signature = "(tt)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StateDirectoryQuotaUsage = reading.SttE(from)
	end },
	["CacheDirectoryQuotaUsage"] = { signature = "(tt)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CacheDirectoryQuotaUsage = reading.SttE(from)
	end },
	["LogsDirectoryQuotaUsage"] = { signature = "(tt)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LogsDirectoryQuotaUsage = reading.SttE(from)
	end },
	["KillMode"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.KillMode = from:s()
	end },
	["KillSignal"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.KillSignal = from:i()
	end },
	["RestartKillSignal"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RestartKillSignal = from:i()
	end },
	["FinalKillSignal"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.FinalKillSignal = from:i()
	end },
	["SendSIGKILL"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SendSIGKILL = from:b()
	end },
	["SendSIGHUP"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SendSIGHUP = from:b()
	end },
	["WatchdogSignal"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.WatchdogSignal = from:i()
	end },
}
--: is(ROWS, Map(String, Row))

local function read_onto(old, from)
	--: is(old, Properties)
	--: is(from, wire.Reader)
	--: returns(Properties)
	local all = {}
	--: is(all, Properties)
	calls.each_property(from, function(name, signature)
		local row = ROWS[name]
		if not row or row.signature ~= signature then return false end
		row.read(from, all)
		return true
	end)
	return {
		Type = calls.newer(all.Type, old.Type),
		ExitType = calls.newer(all.ExitType, old.ExitType),
		Restart = calls.newer(all.Restart, old.Restart),
		RestartMode = calls.newer(all.RestartMode, old.RestartMode),
		PIDFile = calls.newer(all.PIDFile, old.PIDFile),
		NotifyAccess = calls.newer(all.NotifyAccess, old.NotifyAccess),
		RestartUSec = calls.newer(all.RestartUSec, old.RestartUSec),
		RestartSteps = calls.newer(all.RestartSteps, old.RestartSteps),
		RestartMaxDelayUSec = calls.newer(all.RestartMaxDelayUSec, old.RestartMaxDelayUSec),
		RestartRandomizedDelayUSec = calls.newer(all.RestartRandomizedDelayUSec, old.RestartRandomizedDelayUSec),
		RestartUSecNext = calls.newer(all.RestartUSecNext, old.RestartUSecNext),
		TimeoutStartUSec = calls.newer(all.TimeoutStartUSec, old.TimeoutStartUSec),
		TimeoutStopUSec = calls.newer(all.TimeoutStopUSec, old.TimeoutStopUSec),
		TimeoutAbortUSec = calls.newer(all.TimeoutAbortUSec, old.TimeoutAbortUSec),
		TimeoutStartFailureMode = calls.newer(all.TimeoutStartFailureMode, old.TimeoutStartFailureMode),
		TimeoutStopFailureMode = calls.newer(all.TimeoutStopFailureMode, old.TimeoutStopFailureMode),
		RuntimeMaxUSec = calls.newer(all.RuntimeMaxUSec, old.RuntimeMaxUSec),
		RuntimeRandomizedExtraUSec = calls.newer(all.RuntimeRandomizedExtraUSec, old.RuntimeRandomizedExtraUSec),
		WatchdogUSec = calls.newer(all.WatchdogUSec, old.WatchdogUSec),
		WatchdogTimestamp = calls.newer(all.WatchdogTimestamp, old.WatchdogTimestamp),
		WatchdogTimestampMonotonic = calls.newer(all.WatchdogTimestampMonotonic, old.WatchdogTimestampMonotonic),
		RootDirectoryStartOnly = calls.newer(all.RootDirectoryStartOnly, old.RootDirectoryStartOnly),
		RemainAfterExit = calls.newer(all.RemainAfterExit, old.RemainAfterExit),
		GuessMainPID = calls.newer(all.GuessMainPID, old.GuessMainPID),
		RestartPreventExitStatus = calls.newer(all.RestartPreventExitStatus, old.RestartPreventExitStatus),
		RestartForceExitStatus = calls.newer(all.RestartForceExitStatus, old.RestartForceExitStatus),
		SuccessExitStatus = calls.newer(all.SuccessExitStatus, old.SuccessExitStatus),
		MainPID = calls.newer(all.MainPID, old.MainPID),
		ControlPID = calls.newer(all.ControlPID, old.ControlPID),
		BusName = calls.newer(all.BusName, old.BusName),
		FileDescriptorStoreMax = calls.newer(all.FileDescriptorStoreMax, old.FileDescriptorStoreMax),
		NFileDescriptorStore = calls.newer(all.NFileDescriptorStore, old.NFileDescriptorStore),
		FileDescriptorStorePreserve = calls.newer(all.FileDescriptorStorePreserve, old.FileDescriptorStorePreserve),
		LUOSession = calls.newer(all.LUOSession, old.LUOSession),
		StatusText = calls.newer(all.StatusText, old.StatusText),
		StatusErrno = calls.newer(all.StatusErrno, old.StatusErrno),
		StatusBusError = calls.newer(all.StatusBusError, old.StatusBusError),
		StatusVarlinkError = calls.newer(all.StatusVarlinkError, old.StatusVarlinkError),
		Result = calls.newer(all.Result, old.Result),
		ReloadResult = calls.newer(all.ReloadResult, old.ReloadResult),
		CleanResult = calls.newer(all.CleanResult, old.CleanResult),
		LiveMountResult = calls.newer(all.LiveMountResult, old.LiveMountResult),
		USBFunctionDescriptors = calls.newer(all.USBFunctionDescriptors, old.USBFunctionDescriptors),
		USBFunctionStrings = calls.newer(all.USBFunctionStrings, old.USBFunctionStrings),
		UID = calls.newer(all.UID, old.UID),
		GID = calls.newer(all.GID, old.GID),
		NRestarts = calls.newer(all.NRestarts, old.NRestarts),
		OOMPolicy = calls.newer(all.OOMPolicy, old.OOMPolicy),
		OpenFile = calls.newer(all.OpenFile, old.OpenFile),
		ExtraFileDescriptorNames = calls.newer(all.ExtraFileDescriptorNames, old.ExtraFileDescriptorNames),
		ReloadSignal = calls.newer(all.ReloadSignal, old.ReloadSignal),
		RefreshOnReload = calls.newer(all.RefreshOnReload, old.RefreshOnReload),
		ExecMainStartTimestamp = calls.newer(all.ExecMainStartTimestamp, old.ExecMainStartTimestamp),
		ExecMainStartTimestampMonotonic = calls.newer(all.ExecMainStartTimestampMonotonic, old.ExecMainStartTimestampMonotonic),
		ExecMainExitTimestamp = calls.newer(all.ExecMainExitTimestamp, old.ExecMainExitTimestamp),
		ExecMainExitTimestampMonotonic = calls.newer(all.ExecMainExitTimestampMonotonic, old.ExecMainExitTimestampMonotonic),
		ExecMainHandoffTimestamp = calls.newer(all.ExecMainHandoffTimestamp, old.ExecMainHandoffTimestamp),
		ExecMainHandoffTimestampMonotonic = calls.newer(all.ExecMainHandoffTimestampMonotonic, old.ExecMainHandoffTimestampMonotonic),
		ExecMainPID = calls.newer(all.ExecMainPID, old.ExecMainPID),
		ExecMainCode = calls.newer(all.ExecMainCode, old.ExecMainCode),
		ExecMainStatus = calls.newer(all.ExecMainStatus, old.ExecMainStatus),
		ExecCondition = calls.newer(all.ExecCondition, old.ExecCondition),
		ExecConditionEx = calls.newer(all.ExecConditionEx, old.ExecConditionEx),
		ExecStartPre = calls.newer(all.ExecStartPre, old.ExecStartPre),
		ExecStartPreEx = calls.newer(all.ExecStartPreEx, old.ExecStartPreEx),
		ExecStart = calls.newer(all.ExecStart, old.ExecStart),
		ExecStartEx = calls.newer(all.ExecStartEx, old.ExecStartEx),
		ExecStartPost = calls.newer(all.ExecStartPost, old.ExecStartPost),
		ExecStartPostEx = calls.newer(all.ExecStartPostEx, old.ExecStartPostEx),
		ExecReload = calls.newer(all.ExecReload, old.ExecReload),
		ExecReloadEx = calls.newer(all.ExecReloadEx, old.ExecReloadEx),
		ExecReloadPost = calls.newer(all.ExecReloadPost, old.ExecReloadPost),
		ExecReloadPostEx = calls.newer(all.ExecReloadPostEx, old.ExecReloadPostEx),
		ExecStop = calls.newer(all.ExecStop, old.ExecStop),
		ExecStopEx = calls.newer(all.ExecStopEx, old.ExecStopEx),
		ExecStopPost = calls.newer(all.ExecStopPost, old.ExecStopPost),
		ExecStopPostEx = calls.newer(all.ExecStopPostEx, old.ExecStopPostEx),
		Slice = calls.newer(all.Slice, old.Slice),
		ControlGroup = calls.newer(all.ControlGroup, old.ControlGroup),
		ControlGroupId = calls.newer(all.ControlGroupId, old.ControlGroupId),
		MemoryCurrent = calls.newer(all.MemoryCurrent, old.MemoryCurrent),
		MemoryPeak = calls.newer(all.MemoryPeak, old.MemoryPeak),
		MemorySwapCurrent = calls.newer(all.MemorySwapCurrent, old.MemorySwapCurrent),
		MemorySwapPeak = calls.newer(all.MemorySwapPeak, old.MemorySwapPeak),
		MemoryZSwapCurrent = calls.newer(all.MemoryZSwapCurrent, old.MemoryZSwapCurrent),
		MemoryAvailable = calls.newer(all.MemoryAvailable, old.MemoryAvailable),
		EffectiveMemoryMax = calls.newer(all.EffectiveMemoryMax, old.EffectiveMemoryMax),
		EffectiveMemoryHigh = calls.newer(all.EffectiveMemoryHigh, old.EffectiveMemoryHigh),
		CPUUsageNSec = calls.newer(all.CPUUsageNSec, old.CPUUsageNSec),
		EffectiveCPUs = calls.newer(all.EffectiveCPUs, old.EffectiveCPUs),
		EffectiveMemoryNodes = calls.newer(all.EffectiveMemoryNodes, old.EffectiveMemoryNodes),
		TasksCurrent = calls.newer(all.TasksCurrent, old.TasksCurrent),
		EffectiveTasksMax = calls.newer(all.EffectiveTasksMax, old.EffectiveTasksMax),
		IPIngressBytes = calls.newer(all.IPIngressBytes, old.IPIngressBytes),
		IPIngressPackets = calls.newer(all.IPIngressPackets, old.IPIngressPackets),
		IPEgressBytes = calls.newer(all.IPEgressBytes, old.IPEgressBytes),
		IPEgressPackets = calls.newer(all.IPEgressPackets, old.IPEgressPackets),
		IOReadBytes = calls.newer(all.IOReadBytes, old.IOReadBytes),
		IOReadOperations = calls.newer(all.IOReadOperations, old.IOReadOperations),
		IOWriteBytes = calls.newer(all.IOWriteBytes, old.IOWriteBytes),
		IOWriteOperations = calls.newer(all.IOWriteOperations, old.IOWriteOperations),
		OOMKills = calls.newer(all.OOMKills, old.OOMKills),
		ManagedOOMKills = calls.newer(all.ManagedOOMKills, old.ManagedOOMKills),
		Delegate = calls.newer(all.Delegate, old.Delegate),
		DelegateControllers = calls.newer(all.DelegateControllers, old.DelegateControllers),
		DelegateSubgroup = calls.newer(all.DelegateSubgroup, old.DelegateSubgroup),
		CPUWeight = calls.newer(all.CPUWeight, old.CPUWeight),
		StartupCPUWeight = calls.newer(all.StartupCPUWeight, old.StartupCPUWeight),
		CPUQuotaPerSecUSec = calls.newer(all.CPUQuotaPerSecUSec, old.CPUQuotaPerSecUSec),
		CPUQuotaPeriodUSec = calls.newer(all.CPUQuotaPeriodUSec, old.CPUQuotaPeriodUSec),
		AllowedCPUs = calls.newer(all.AllowedCPUs, old.AllowedCPUs),
		StartupAllowedCPUs = calls.newer(all.StartupAllowedCPUs, old.StartupAllowedCPUs),
		AllowedMemoryNodes = calls.newer(all.AllowedMemoryNodes, old.AllowedMemoryNodes),
		StartupAllowedMemoryNodes = calls.newer(all.StartupAllowedMemoryNodes, old.StartupAllowedMemoryNodes),
		CPUSetPartition = calls.newer(all.CPUSetPartition, old.CPUSetPartition),
		IOAccounting = calls.newer(all.IOAccounting, old.IOAccounting),
		IOWeight = calls.newer(all.IOWeight, old.IOWeight),
		StartupIOWeight = calls.newer(all.StartupIOWeight, old.StartupIOWeight),
		IODeviceWeight = calls.newer(all.IODeviceWeight, old.IODeviceWeight),
		IOReadBandwidthMax = calls.newer(all.IOReadBandwidthMax, old.IOReadBandwidthMax),
		IOWriteBandwidthMax = calls.newer(all.IOWriteBandwidthMax, old.IOWriteBandwidthMax),
		IOReadIOPSMax = calls.newer(all.IOReadIOPSMax, old.IOReadIOPSMax),
		IOWriteIOPSMax = calls.newer(all.IOWriteIOPSMax, old.IOWriteIOPSMax),
		IODeviceLatencyTargetUSec = calls.newer(all.IODeviceLatencyTargetUSec, old.IODeviceLatencyTargetUSec),
		MemoryAccounting = calls.newer(all.MemoryAccounting, old.MemoryAccounting),
		MemoryMin = calls.newer(all.MemoryMin, old.MemoryMin),
		MemoryLow = calls.newer(all.MemoryLow, old.MemoryLow),
		StartupMemoryLow = calls.newer(all.StartupMemoryLow, old.StartupMemoryLow),
		MemoryHigh = calls.newer(all.MemoryHigh, old.MemoryHigh),
		StartupMemoryHigh = calls.newer(all.StartupMemoryHigh, old.StartupMemoryHigh),
		MemoryMax = calls.newer(all.MemoryMax, old.MemoryMax),
		StartupMemoryMax = calls.newer(all.StartupMemoryMax, old.StartupMemoryMax),
		MemorySwapMax = calls.newer(all.MemorySwapMax, old.MemorySwapMax),
		StartupMemorySwapMax = calls.newer(all.StartupMemorySwapMax, old.StartupMemorySwapMax),
		MemoryZSwapMax = calls.newer(all.MemoryZSwapMax, old.MemoryZSwapMax),
		StartupMemoryZSwapMax = calls.newer(all.StartupMemoryZSwapMax, old.StartupMemoryZSwapMax),
		MemoryZSwapWriteback = calls.newer(all.MemoryZSwapWriteback, old.MemoryZSwapWriteback),
		DevicePolicy = calls.newer(all.DevicePolicy, old.DevicePolicy),
		DeviceAllow = calls.newer(all.DeviceAllow, old.DeviceAllow),
		TasksAccounting = calls.newer(all.TasksAccounting, old.TasksAccounting),
		TasksMax = calls.newer(all.TasksMax, old.TasksMax),
		IPAccounting = calls.newer(all.IPAccounting, old.IPAccounting),
		IPAddressAllow = calls.newer(all.IPAddressAllow, old.IPAddressAllow),
		IPAddressDeny = calls.newer(all.IPAddressDeny, old.IPAddressDeny),
		IPIngressFilterPath = calls.newer(all.IPIngressFilterPath, old.IPIngressFilterPath),
		IPEgressFilterPath = calls.newer(all.IPEgressFilterPath, old.IPEgressFilterPath),
		DisableControllers = calls.newer(all.DisableControllers, old.DisableControllers),
		ManagedOOMSwap = calls.newer(all.ManagedOOMSwap, old.ManagedOOMSwap),
		ManagedOOMMemoryPressure = calls.newer(all.ManagedOOMMemoryPressure, old.ManagedOOMMemoryPressure),
		ManagedOOMMemoryPressureLimit = calls.newer(all.ManagedOOMMemoryPressureLimit, old.ManagedOOMMemoryPressureLimit),
		ManagedOOMMemoryPressureDurationUSec = calls.newer(all.ManagedOOMMemoryPressureDurationUSec, old.ManagedOOMMemoryPressureDurationUSec),
		ManagedOOMPreference = calls.newer(all.ManagedOOMPreference, old.ManagedOOMPreference),
		OOMRules = calls.newer(all.OOMRules, old.OOMRules),
		BPFProgram = calls.newer(all.BPFProgram, old.BPFProgram),
		SocketBindAllow = calls.newer(all.SocketBindAllow, old.SocketBindAllow),
		SocketBindDeny = calls.newer(all.SocketBindDeny, old.SocketBindDeny),
		RestrictNetworkInterfaces = calls.newer(all.RestrictNetworkInterfaces, old.RestrictNetworkInterfaces),
		BindNetworkInterface = calls.newer(all.BindNetworkInterface, old.BindNetworkInterface),
		MemoryPressureWatch = calls.newer(all.MemoryPressureWatch, old.MemoryPressureWatch),
		MemoryPressureThresholdUSec = calls.newer(all.MemoryPressureThresholdUSec, old.MemoryPressureThresholdUSec),
		CPUPressureWatch = calls.newer(all.CPUPressureWatch, old.CPUPressureWatch),
		CPUPressureThresholdUSec = calls.newer(all.CPUPressureThresholdUSec, old.CPUPressureThresholdUSec),
		IOPressureWatch = calls.newer(all.IOPressureWatch, old.IOPressureWatch),
		IOPressureThresholdUSec = calls.newer(all.IOPressureThresholdUSec, old.IOPressureThresholdUSec),
		NFTSet = calls.newer(all.NFTSet, old.NFTSet),
		CoredumpReceive = calls.newer(all.CoredumpReceive, old.CoredumpReceive),
		Environment = calls.newer(all.Environment, old.Environment),
		EnvironmentFiles = calls.newer(all.EnvironmentFiles, old.EnvironmentFiles),
		PassEnvironment = calls.newer(all.PassEnvironment, old.PassEnvironment),
		UnsetEnvironment = calls.newer(all.UnsetEnvironment, old.UnsetEnvironment),
		UMask = calls.newer(all.UMask, old.UMask),
		LimitCPU = calls.newer(all.LimitCPU, old.LimitCPU),
		LimitCPUSoft = calls.newer(all.LimitCPUSoft, old.LimitCPUSoft),
		LimitFSIZE = calls.newer(all.LimitFSIZE, old.LimitFSIZE),
		LimitFSIZESoft = calls.newer(all.LimitFSIZESoft, old.LimitFSIZESoft),
		LimitDATA = calls.newer(all.LimitDATA, old.LimitDATA),
		LimitDATASoft = calls.newer(all.LimitDATASoft, old.LimitDATASoft),
		LimitSTACK = calls.newer(all.LimitSTACK, old.LimitSTACK),
		LimitSTACKSoft = calls.newer(all.LimitSTACKSoft, old.LimitSTACKSoft),
		LimitCORE = calls.newer(all.LimitCORE, old.LimitCORE),
		LimitCORESoft = calls.newer(all.LimitCORESoft, old.LimitCORESoft),
		LimitRSS = calls.newer(all.LimitRSS, old.LimitRSS),
		LimitRSSSoft = calls.newer(all.LimitRSSSoft, old.LimitRSSSoft),
		LimitNOFILE = calls.newer(all.LimitNOFILE, old.LimitNOFILE),
		LimitNOFILESoft = calls.newer(all.LimitNOFILESoft, old.LimitNOFILESoft),
		LimitAS = calls.newer(all.LimitAS, old.LimitAS),
		LimitASSoft = calls.newer(all.LimitASSoft, old.LimitASSoft),
		LimitNPROC = calls.newer(all.LimitNPROC, old.LimitNPROC),
		LimitNPROCSoft = calls.newer(all.LimitNPROCSoft, old.LimitNPROCSoft),
		LimitMEMLOCK = calls.newer(all.LimitMEMLOCK, old.LimitMEMLOCK),
		LimitMEMLOCKSoft = calls.newer(all.LimitMEMLOCKSoft, old.LimitMEMLOCKSoft),
		LimitLOCKS = calls.newer(all.LimitLOCKS, old.LimitLOCKS),
		LimitLOCKSSoft = calls.newer(all.LimitLOCKSSoft, old.LimitLOCKSSoft),
		LimitSIGPENDING = calls.newer(all.LimitSIGPENDING, old.LimitSIGPENDING),
		LimitSIGPENDINGSoft = calls.newer(all.LimitSIGPENDINGSoft, old.LimitSIGPENDINGSoft),
		LimitMSGQUEUE = calls.newer(all.LimitMSGQUEUE, old.LimitMSGQUEUE),
		LimitMSGQUEUESoft = calls.newer(all.LimitMSGQUEUESoft, old.LimitMSGQUEUESoft),
		LimitNICE = calls.newer(all.LimitNICE, old.LimitNICE),
		LimitNICESoft = calls.newer(all.LimitNICESoft, old.LimitNICESoft),
		LimitRTPRIO = calls.newer(all.LimitRTPRIO, old.LimitRTPRIO),
		LimitRTPRIOSoft = calls.newer(all.LimitRTPRIOSoft, old.LimitRTPRIOSoft),
		LimitRTTIME = calls.newer(all.LimitRTTIME, old.LimitRTTIME),
		LimitRTTIMESoft = calls.newer(all.LimitRTTIMESoft, old.LimitRTTIMESoft),
		WorkingDirectory = calls.newer(all.WorkingDirectory, old.WorkingDirectory),
		RootDirectory = calls.newer(all.RootDirectory, old.RootDirectory),
		RootImage = calls.newer(all.RootImage, old.RootImage),
		RootImageOptions = calls.newer(all.RootImageOptions, old.RootImageOptions),
		RootHash = calls.newer(all.RootHash, old.RootHash),
		RootHashPath = calls.newer(all.RootHashPath, old.RootHashPath),
		RootHashSignature = calls.newer(all.RootHashSignature, old.RootHashSignature),
		RootHashSignaturePath = calls.newer(all.RootHashSignaturePath, old.RootHashSignaturePath),
		RootVerity = calls.newer(all.RootVerity, old.RootVerity),
		RootEphemeral = calls.newer(all.RootEphemeral, old.RootEphemeral),
		RootMStack = calls.newer(all.RootMStack, old.RootMStack),
		ExtensionDirectories = calls.newer(all.ExtensionDirectories, old.ExtensionDirectories),
		ExtensionImages = calls.newer(all.ExtensionImages, old.ExtensionImages),
		MountImages = calls.newer(all.MountImages, old.MountImages),
		OOMScoreAdjust = calls.newer(all.OOMScoreAdjust, old.OOMScoreAdjust),
		CoredumpFilter = calls.newer(all.CoredumpFilter, old.CoredumpFilter),
		Nice = calls.newer(all.Nice, old.Nice),
		IOSchedulingClass = calls.newer(all.IOSchedulingClass, old.IOSchedulingClass),
		IOSchedulingPriority = calls.newer(all.IOSchedulingPriority, old.IOSchedulingPriority),
		CPUSchedulingPolicy = calls.newer(all.CPUSchedulingPolicy, old.CPUSchedulingPolicy),
		CPUSchedulingPriority = calls.newer(all.CPUSchedulingPriority, old.CPUSchedulingPriority),
		CPUAffinity = calls.newer(all.CPUAffinity, old.CPUAffinity),
		CPUAffinityFromNUMA = calls.newer(all.CPUAffinityFromNUMA, old.CPUAffinityFromNUMA),
		NUMAPolicy = calls.newer(all.NUMAPolicy, old.NUMAPolicy),
		NUMAMask = calls.newer(all.NUMAMask, old.NUMAMask),
		TimerSlackNSec = calls.newer(all.TimerSlackNSec, old.TimerSlackNSec),
		CPUSchedulingResetOnFork = calls.newer(all.CPUSchedulingResetOnFork, old.CPUSchedulingResetOnFork),
		NonBlocking = calls.newer(all.NonBlocking, old.NonBlocking),
		StandardInput = calls.newer(all.StandardInput, old.StandardInput),
		StandardInputFileDescriptorName = calls.newer(all.StandardInputFileDescriptorName, old.StandardInputFileDescriptorName),
		StandardInputData = calls.newer(all.StandardInputData, old.StandardInputData),
		StandardOutput = calls.newer(all.StandardOutput, old.StandardOutput),
		StandardOutputFileDescriptorName = calls.newer(all.StandardOutputFileDescriptorName, old.StandardOutputFileDescriptorName),
		StandardError = calls.newer(all.StandardError, old.StandardError),
		StandardErrorFileDescriptorName = calls.newer(all.StandardErrorFileDescriptorName, old.StandardErrorFileDescriptorName),
		TTYPath = calls.newer(all.TTYPath, old.TTYPath),
		TTYReset = calls.newer(all.TTYReset, old.TTYReset),
		TTYVHangup = calls.newer(all.TTYVHangup, old.TTYVHangup),
		TTYVTDisallocate = calls.newer(all.TTYVTDisallocate, old.TTYVTDisallocate),
		TTYRows = calls.newer(all.TTYRows, old.TTYRows),
		TTYColumns = calls.newer(all.TTYColumns, old.TTYColumns),
		SyslogPriority = calls.newer(all.SyslogPriority, old.SyslogPriority),
		SyslogIdentifier = calls.newer(all.SyslogIdentifier, old.SyslogIdentifier),
		SyslogLevelPrefix = calls.newer(all.SyslogLevelPrefix, old.SyslogLevelPrefix),
		SyslogLevel = calls.newer(all.SyslogLevel, old.SyslogLevel),
		SyslogFacility = calls.newer(all.SyslogFacility, old.SyslogFacility),
		LogLevelMax = calls.newer(all.LogLevelMax, old.LogLevelMax),
		LogRateLimitIntervalUSec = calls.newer(all.LogRateLimitIntervalUSec, old.LogRateLimitIntervalUSec),
		LogRateLimitBurst = calls.newer(all.LogRateLimitBurst, old.LogRateLimitBurst),
		LogExtraFields = calls.newer(all.LogExtraFields, old.LogExtraFields),
		LogFilterPatterns = calls.newer(all.LogFilterPatterns, old.LogFilterPatterns),
		LogNamespace = calls.newer(all.LogNamespace, old.LogNamespace),
		SecureBits = calls.newer(all.SecureBits, old.SecureBits),
		CapabilityBoundingSet = calls.newer(all.CapabilityBoundingSet, old.CapabilityBoundingSet),
		AmbientCapabilities = calls.newer(all.AmbientCapabilities, old.AmbientCapabilities),
		User = calls.newer(all.User, old.User),
		Group = calls.newer(all.Group, old.Group),
		DynamicUser = calls.newer(all.DynamicUser, old.DynamicUser),
		SetLoginEnvironment = calls.newer(all.SetLoginEnvironment, old.SetLoginEnvironment),
		RemoveIPC = calls.newer(all.RemoveIPC, old.RemoveIPC),
		SetCredential = calls.newer(all.SetCredential, old.SetCredential),
		SetCredentialEncrypted = calls.newer(all.SetCredentialEncrypted, old.SetCredentialEncrypted),
		LoadCredential = calls.newer(all.LoadCredential, old.LoadCredential),
		LoadCredentialEncrypted = calls.newer(all.LoadCredentialEncrypted, old.LoadCredentialEncrypted),
		ImportCredential = calls.newer(all.ImportCredential, old.ImportCredential),
		ImportCredentialEx = calls.newer(all.ImportCredentialEx, old.ImportCredentialEx),
		SupplementaryGroups = calls.newer(all.SupplementaryGroups, old.SupplementaryGroups),
		PAMName = calls.newer(all.PAMName, old.PAMName),
		ReadWritePaths = calls.newer(all.ReadWritePaths, old.ReadWritePaths),
		ReadOnlyPaths = calls.newer(all.ReadOnlyPaths, old.ReadOnlyPaths),
		InaccessiblePaths = calls.newer(all.InaccessiblePaths, old.InaccessiblePaths),
		ExecPaths = calls.newer(all.ExecPaths, old.ExecPaths),
		NoExecPaths = calls.newer(all.NoExecPaths, old.NoExecPaths),
		ExecSearchPath = calls.newer(all.ExecSearchPath, old.ExecSearchPath),
		MountFlags = calls.newer(all.MountFlags, old.MountFlags),
		PrivateTmp = calls.newer(all.PrivateTmp, old.PrivateTmp),
		PrivateTmpEx = calls.newer(all.PrivateTmpEx, old.PrivateTmpEx),
		PrivateDevices = calls.newer(all.PrivateDevices, old.PrivateDevices),
		ProtectClock = calls.newer(all.ProtectClock, old.ProtectClock),
		ProtectKernelTunables = calls.newer(all.ProtectKernelTunables, old.ProtectKernelTunables),
		ProtectKernelModules = calls.newer(all.ProtectKernelModules, old.ProtectKernelModules),
		ProtectKernelLogs = calls.newer(all.ProtectKernelLogs, old.ProtectKernelLogs),
		ProtectControlGroups = calls.newer(all.ProtectControlGroups, old.ProtectControlGroups),
		ProtectControlGroupsEx = calls.newer(all.ProtectControlGroupsEx, old.ProtectControlGroupsEx),
		PrivateNetwork = calls.newer(all.PrivateNetwork, old.PrivateNetwork),
		PrivateUsers = calls.newer(all.PrivateUsers, old.PrivateUsers),
		PrivateUsersEx = calls.newer(all.PrivateUsersEx, old.PrivateUsersEx),
		PrivateMounts = calls.newer(all.PrivateMounts, old.PrivateMounts),
		PrivateIPC = calls.newer(all.PrivateIPC, old.PrivateIPC),
		PrivatePIDs = calls.newer(all.PrivatePIDs, old.PrivatePIDs),
		ProtectHome = calls.newer(all.ProtectHome, old.ProtectHome),
		ProtectSystem = calls.newer(all.ProtectSystem, old.ProtectSystem),
		SameProcessGroup = calls.newer(all.SameProcessGroup, old.SameProcessGroup),
		UtmpIdentifier = calls.newer(all.UtmpIdentifier, old.UtmpIdentifier),
		UtmpMode = calls.newer(all.UtmpMode, old.UtmpMode),
		SELinuxContext = calls.newer(all.SELinuxContext, old.SELinuxContext),
		AppArmorProfile = calls.newer(all.AppArmorProfile, old.AppArmorProfile),
		SmackProcessLabel = calls.newer(all.SmackProcessLabel, old.SmackProcessLabel),
		IgnoreSIGPIPE = calls.newer(all.IgnoreSIGPIPE, old.IgnoreSIGPIPE),
		NoNewPrivileges = calls.newer(all.NoNewPrivileges, old.NoNewPrivileges),
		SystemCallFilter = calls.newer(all.SystemCallFilter, old.SystemCallFilter),
		SystemCallArchitectures = calls.newer(all.SystemCallArchitectures, old.SystemCallArchitectures),
		SystemCallErrorNumber = calls.newer(all.SystemCallErrorNumber, old.SystemCallErrorNumber),
		SystemCallLog = calls.newer(all.SystemCallLog, old.SystemCallLog),
		Personality = calls.newer(all.Personality, old.Personality),
		LockPersonality = calls.newer(all.LockPersonality, old.LockPersonality),
		RestrictAddressFamilies = calls.newer(all.RestrictAddressFamilies, old.RestrictAddressFamilies),
		RuntimeDirectorySymlink = calls.newer(all.RuntimeDirectorySymlink, old.RuntimeDirectorySymlink),
		RuntimeDirectoryPreserve = calls.newer(all.RuntimeDirectoryPreserve, old.RuntimeDirectoryPreserve),
		RuntimeDirectoryMode = calls.newer(all.RuntimeDirectoryMode, old.RuntimeDirectoryMode),
		RuntimeDirectory = calls.newer(all.RuntimeDirectory, old.RuntimeDirectory),
		StateDirectorySymlink = calls.newer(all.StateDirectorySymlink, old.StateDirectorySymlink),
		StateDirectoryMode = calls.newer(all.StateDirectoryMode, old.StateDirectoryMode),
		StateDirectoryAccounting = calls.newer(all.StateDirectoryAccounting, old.StateDirectoryAccounting),
		StateDirectoryQuota = calls.newer(all.StateDirectoryQuota, old.StateDirectoryQuota),
		StateDirectory = calls.newer(all.StateDirectory, old.StateDirectory),
		CacheDirectorySymlink = calls.newer(all.CacheDirectorySymlink, old.CacheDirectorySymlink),
		CacheDirectoryMode = calls.newer(all.CacheDirectoryMode, old.CacheDirectoryMode),
		CacheDirectoryAccounting = calls.newer(all.CacheDirectoryAccounting, old.CacheDirectoryAccounting),
		CacheDirectoryQuota = calls.newer(all.CacheDirectoryQuota, old.CacheDirectoryQuota),
		CacheDirectory = calls.newer(all.CacheDirectory, old.CacheDirectory),
		LogsDirectorySymlink = calls.newer(all.LogsDirectorySymlink, old.LogsDirectorySymlink),
		LogsDirectoryMode = calls.newer(all.LogsDirectoryMode, old.LogsDirectoryMode),
		LogsDirectoryAccounting = calls.newer(all.LogsDirectoryAccounting, old.LogsDirectoryAccounting),
		LogsDirectoryQuota = calls.newer(all.LogsDirectoryQuota, old.LogsDirectoryQuota),
		LogsDirectory = calls.newer(all.LogsDirectory, old.LogsDirectory),
		ConfigurationDirectoryMode = calls.newer(all.ConfigurationDirectoryMode, old.ConfigurationDirectoryMode),
		ConfigurationDirectory = calls.newer(all.ConfigurationDirectory, old.ConfigurationDirectory),
		TimeoutCleanUSec = calls.newer(all.TimeoutCleanUSec, old.TimeoutCleanUSec),
		MemoryDenyWriteExecute = calls.newer(all.MemoryDenyWriteExecute, old.MemoryDenyWriteExecute),
		RestrictRealtime = calls.newer(all.RestrictRealtime, old.RestrictRealtime),
		RestrictSUIDSGID = calls.newer(all.RestrictSUIDSGID, old.RestrictSUIDSGID),
		RestrictNamespaces = calls.newer(all.RestrictNamespaces, old.RestrictNamespaces),
		DelegateNamespaces = calls.newer(all.DelegateNamespaces, old.DelegateNamespaces),
		RestrictFileSystems = calls.newer(all.RestrictFileSystems, old.RestrictFileSystems),
		BindPaths = calls.newer(all.BindPaths, old.BindPaths),
		BindReadOnlyPaths = calls.newer(all.BindReadOnlyPaths, old.BindReadOnlyPaths),
		TemporaryFileSystem = calls.newer(all.TemporaryFileSystem, old.TemporaryFileSystem),
		MountAPIVFS = calls.newer(all.MountAPIVFS, old.MountAPIVFS),
		BindLogSockets = calls.newer(all.BindLogSockets, old.BindLogSockets),
		KeyringMode = calls.newer(all.KeyringMode, old.KeyringMode),
		ProtectProc = calls.newer(all.ProtectProc, old.ProtectProc),
		ProcSubset = calls.newer(all.ProcSubset, old.ProcSubset),
		ProtectHostname = calls.newer(all.ProtectHostname, old.ProtectHostname),
		ProtectHostnameEx = calls.newer(all.ProtectHostnameEx, old.ProtectHostnameEx),
		PrivateBPF = calls.newer(all.PrivateBPF, old.PrivateBPF),
		BPFDelegateCommands = calls.newer(all.BPFDelegateCommands, old.BPFDelegateCommands),
		BPFDelegateMaps = calls.newer(all.BPFDelegateMaps, old.BPFDelegateMaps),
		BPFDelegatePrograms = calls.newer(all.BPFDelegatePrograms, old.BPFDelegatePrograms),
		BPFDelegateAttachments = calls.newer(all.BPFDelegateAttachments, old.BPFDelegateAttachments),
		MemoryKSM = calls.newer(all.MemoryKSM, old.MemoryKSM),
		MemoryTHP = calls.newer(all.MemoryTHP, old.MemoryTHP),
		UserNamespacePath = calls.newer(all.UserNamespacePath, old.UserNamespacePath),
		NetworkNamespacePath = calls.newer(all.NetworkNamespacePath, old.NetworkNamespacePath),
		IPCNamespacePath = calls.newer(all.IPCNamespacePath, old.IPCNamespacePath),
		RootImagePolicy = calls.newer(all.RootImagePolicy, old.RootImagePolicy),
		MountImagePolicy = calls.newer(all.MountImagePolicy, old.MountImagePolicy),
		ExtensionImagePolicy = calls.newer(all.ExtensionImagePolicy, old.ExtensionImagePolicy),
		StateDirectoryQuotaUsage = calls.newer(all.StateDirectoryQuotaUsage, old.StateDirectoryQuotaUsage),
		CacheDirectoryQuotaUsage = calls.newer(all.CacheDirectoryQuotaUsage, old.CacheDirectoryQuotaUsage),
		LogsDirectoryQuotaUsage = calls.newer(all.LogsDirectoryQuotaUsage, old.LogsDirectoryQuotaUsage),
		KillMode = calls.newer(all.KillMode, old.KillMode),
		KillSignal = calls.newer(all.KillSignal, old.KillSignal),
		RestartKillSignal = calls.newer(all.RestartKillSignal, old.RestartKillSignal),
		FinalKillSignal = calls.newer(all.FinalKillSignal, old.FinalKillSignal),
		SendSIGKILL = calls.newer(all.SendSIGKILL, old.SendSIGKILL),
		SendSIGHUP = calls.newer(all.SendSIGHUP, old.SendSIGHUP),
		WatchdogSignal = calls.newer(all.WatchdogSignal, old.WatchdogSignal)
	}
end

-- All of its properties, now and whenever some change (dbus.mirrored_objects).
local function follow(object, options, tell)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(tell, Function({ Optional(Properties), Optional(problems.Problem) }, {}))
	--: returns(live.MirrorSubscription)
	local none = {}
	--: is(none, Properties)
	return live.mirror_typed_properties(object, NAME, options, none, read_onto, tell)
end

return { call = call, read = read, NAME = NAME, follow = follow }
