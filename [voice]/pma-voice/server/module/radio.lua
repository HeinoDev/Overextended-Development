
local msgpack_pack_args = msgpack.pack_args

local radioChecks = {}
local monitoredChannels = {}

function canJoinChannel(source, radioChannel)
	if radioChecks[radioChannel] then
		return radioChecks[radioChannel](source)
	end
	return true
end

function addChannelCheck(channel, cb)
	local channelType = type(channel)
	local cbType = type(cb)
	if channelType ~= "number" then
		error(("'channel' expected 'number' got '%s'"):format(channelType))
	end
	if cbType ~= 'table' or not cb.__cfx_functionReference then
		error(("'cb' expected 'function' got '%s'"):format(cbType))
	end
	radioChecks[channel] = cb
	logger.info("%s added a check to channel %s", GetInvokingResource(), channel)
end

exports('addChannelCheck', addChannelCheck)

function removeChannelCheck(channel)
	local channelType = type(channel)
	if channelType ~= "number" then
		error(("'channel' expected 'number' got '%s'"):format(channelType))
	end
	radioChecks[channel] = nil
	logger.info("%s removed check for channel %s", GetInvokingResource(), channel)
end

exports("removeChannelCheck", removeChannelCheck)

local function radioNameGetter_orig(source)
	return GetPlayerName(source)
end
local radioNameGetter = radioNameGetter_orig

local function triggerEventForRadioChannel(eventName, radioTbl, ...)
		local payload = msgpack_pack_args(...)
		for player, _ in pairs(radioTbl) do
			TriggerClientEventInternal(eventName, player, payload, payload:len())
		end
end

function overrideRadioNameGetter(channel, cb)
	local cbType = type(cb)
	if cbType == 'table' and not cb.__cfx_functionReference then
		error(("'cb' expected 'function' got '%s'"):format(cbType))
	end
	radioNameGetter = cb
	logger.info("%s added a check to channel %s", GetInvokingResource(), channel)
end

exports('overrideRadioNameGetter', overrideRadioNameGetter)

local function syncRadioChannel(channel, player)
	local members = radioData[channel]
	if not next(members) then
		radioData[channel] = nil
		return
	end

	local names = {}
	if GetConvarInt('voice_syncPlayerNames', 0) == 1 then
		for member in pairs(members) do names[member] = radioNameGetter(member) end
	end
	if player then
		TriggerClientEvent('pma-voice:syncRadioChannel', player, channel, members, names)
	else
		triggerEventForRadioChannel('pma-voice:syncRadioChannel', members, channel, members, names)
	end
end

function removePlayerFromRadio(player, channel)
	local members = radioData[channel]
	if not members or members[player] == nil then return end

	members[player] = nil
	TriggerClientEvent('pma-voice:syncRadioChannel', player, channel, false)
	syncRadioChannel(channel)
end

local function updateRadioMembership(player, channel, join)
	if join and GetConvarInt('voice_enableRadios', 1) ~= 1 then return false end
	if not channel or channel <= 0 or channel ~= channel or channel == math.huge then return false end
	if join then
		local members = radioData[channel]
		if members and members[player] ~= nil then
			syncRadioChannel(channel, player)
			return true
		end
		if not canJoinChannel(player, channel) then return false end
		members = members or {}
		radioData[channel] = members
		members[player] = false
		syncRadioChannel(channel)
		return true
	end

	if voiceData[player] and voiceData[player].radio == channel then return false end
	removePlayerFromRadio(player, channel)
	return true
end

local function setRadioMembership(player, channel, join)
	if join then
		if not updateRadioMembership(player, channel, true) then return false end
		monitoredChannels[player] = monitoredChannels[player] or {}
		monitoredChannels[player][channel] = true
		return true
	end

	local channels = monitoredChannels[player]
	if not channels or not channel or not channels[channel] then return false end
	channels[channel] = nil
	if not next(channels) then monitoredChannels[player] = nil end
	if voiceData[player] and voiceData[player].radio == channel then return true end
	return updateRadioMembership(player, channel, false)
end

AddEventHandler('playerDropped', function()
	monitoredChannels[source] = nil
end)

exports('setRadioMembership', function(player, channel, join)
	return setRadioMembership(player, tonumber(channel), join == true)
end)

RegisterNetEvent('pma-voice:setRadioMembership', function(channel, join)
	if type(join) ~= 'boolean' then return end
	setRadioMembership(source, tonumber(channel), join)
end)

function setPlayerRadio(player, requested)
	if GetConvarInt('voice_enableRadios', 1) ~= 1 then return end
	local channel = tonumber(requested)
	if not channel or channel < 0 or channel ~= channel or channel == math.huge then
		local message = ("'radioChannel' expected a finite nonnegative number, got: %s"):format(type(requested))
		if GetInvokingResource() then error(message) end
		return logger.warn('%s sent an invalid radio channel: %s', player, message)
	end

	local voice = voiceData[player] or defaultTable(player)
	voiceData[player] = voice
	local previous = voice.radio
	if previous ~= 0 and previous ~= channel then
		local monitored = monitoredChannels[player]
		if monitored and monitored[previous] then
			radioData[previous][player] = false
			syncRadioChannel(previous)
		else
			removePlayerFromRadio(player, previous)
		end
	end

	local accepted = channel == 0 or updateRadioMembership(player, channel, true)
	voice.radio = accepted and channel or 0
	Player(player).state.radioChannel = voice.radio
	TriggerClientEvent('pma-voice:clSetPlayerRadio', player, voice.radio)
	if not accepted then TriggerClientEvent('pma-voice:radioChangeRejected', player) end
end

exports('setPlayerRadio', setPlayerRadio)

RegisterNetEvent('pma-voice:setPlayerRadio', function(channel)
	setPlayerRadio(source, channel)
end)

RegisterNetEvent('pma-voice:setTalkingOnRadio', function(talking)
	if GetConvarInt('voice_enableRadios', 1) ~= 1 or type(talking) ~= 'boolean' then return end
	local voice = voiceData[source]
	if not voice then return end

	local members = radioData[voice.radio]
	if not members or members[source] == nil then return end
	members[source] = talking
	triggerEventForRadioChannel('pma-voice:setTalkingOnRadio', members, source, talking, voice.radio)
end)

AddEventHandler("onResourceStop", function(resource)
	for channel, cfxFunctionRef in pairs(radioChecks) do
		local functionRef = cfxFunctionRef.__cfx_functionReference
		local functionResource = string.match(functionRef, resource)
		if functionResource then
			radioChecks[channel] = nil
			logger.warn('Channel %s had its radio check removed because the resource that gave the checks stopped',
				channel)
		end
	end

	if type(radioNameGetter) == "table" then
		local radioRef = radioNameGetter.__cfx_functionReference
		if radioRef then
			local isResource = string.match(radioRef, resource)
			if isResource then
				radioNameGetter = radioNameGetter_orig
				logger.warn(
					'Radio name getter is resetting to default because the resource that gave the cb got turned off')
			end
		end
	end
end)
