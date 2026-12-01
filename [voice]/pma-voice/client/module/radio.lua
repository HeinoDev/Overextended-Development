local radioChannel = 0
local radioChannels = {}
local disableRadioAnim = false
local radioAnim = {
	dict = "random@arrests",
	anim = "generic_radio_enter",
}

function isRadioEnabled()
	return radioEnabled and LocalPlayer.state.disableRadio == 0
end

function getRadioTransmitTargets()
	local channel = radioChannels[radioChannel]
	return channel and channel.members or {}
end

local function getRadioMembers(channel)
	local data = radioChannels[channel or radioChannel]
	local members = {}
	if data then
		for id, talking in pairs(data.members) do
			members[id] = { talking = talking, name = data.names[id] }
		end
	end
	return members
end

exports('getRadioMembers', getRadioMembers)

local function updateRadioHud()
	local enabled = isRadioEnabled()
	local members = {}
	if enabled and GetConvarInt('voice_showRadioMembers', 0) == 1 then
		for id, member in pairs(getRadioMembers()) do
			members[#members + 1] = { id = id, talking = member.talking, name = member.name or tostring(id) }
		end
		table.sort(members, function(a, b) return a.id < b.id end)
	end
	sendUIMessage({ radioChannel = radioChannel, radioEnabled = enabled, radioMembers = members })
end

local function refreshRadio()
	local previous = radioData
	radioData = {}
	local enabled = isRadioEnabled()

	if enabled then
		for _, channel in pairs(radioChannels) do
			for member, talking in pairs(channel.members) do
				radioData[member] = radioData[member] or talking
			end
		end
	end

	for member, talking in pairs(previous) do
		if member ~= playerServerId and talking and not radioData[member] then
			toggleVoice(member, callData[member], callData[member] and 'call' or 'radio')
		end
	end

	if enabled then handleRadioAndCallInit() end
	if radioPressed then
		MumbleClearVoiceTargetPlayers(voiceTarget)
		addVoiceTargets(enabled and getRadioTransmitTargets() or {}, callData)
	end

	updateRadioHud()
end

RegisterNetEvent('pma-voice:syncRadioChannel', function(channel, members, names)
	radioChannels[channel] = members and { members = members, names = names } or nil
	refreshRadio()
end)

RegisterNetEvent('pma-voice:setTalkingOnRadio', function(member, talking, channel)
	local data = radioChannels[channel]
	if not data or data.members[member] == nil then return end
	data.members[member] = talking
	if channel == radioChannel then updateRadioHud() end
	if not isRadioEnabled() then return end

	local wasTalking = radioData[member]
	local isTalking = false
	for _, subscribed in pairs(radioChannels) do
		if subscribed.members[member] then
			isTalking = true
			break
		end
	end
	radioData[member] = isTalking
	if member == playerServerId or wasTalking == isTalking then return end

	local onCall = callData[member]
	toggleVoice(member, isTalking or onCall, onCall and 'call' or 'radio')
	playMicClicks(isTalking)
end)

RegisterNetEvent('pma-voice:radioChangeRejected', function()
	logger.info('The server rejected your radio change.')
end)

function setRadioChannel(channel)
	if GetConvarInt('voice_enableRadios', 1) ~= 1 then return end
	type_check({ channel, 'number' })
	if radioPressed then ExecuteCommand('-radiotalk') end
	TriggerServerEvent('pma-voice:setPlayerRadio', channel)
end

exports('setRadioMembership', function(channel, join)
	type_check({ channel, 'number' }, { join, 'boolean' })
	TriggerServerEvent('pma-voice:setRadioMembership', channel, join)
end)

exports('setRadioChannel', setRadioChannel)
exports('SetRadioChannel', setRadioChannel)

exports('removePlayerFromRadio', function()
	setRadioChannel(0)
end)

exports('addPlayerToRadio', function(_radio)
	local radio = tonumber(_radio)
	if radio then
		setRadioChannel(radio)
	end
end)

exports('toggleRadioAnim', function()
	disableRadioAnim = not disableRadioAnim
	TriggerEvent('pma-voice:toggleRadioAnim', disableRadioAnim)
end)

exports("setDisableRadioAnim", function(shouldDisable)
	disableRadioAnim = shouldDisable
end)

exports('getRadioAnimState', function()
	return disableRadioAnim
end)

function isDead()
	if LocalPlayer.state.isDead then
		return true
	elseif IsPlayerDead(PlayerId()) then
		return true
	end
	return false
end

function isRadioAnimEnabled()
	if
		GetConvarInt('voice_enableRadioAnim', 1) == 1
		and not (GetConvarInt('voice_disableVehicleRadioAnim', 0) == 1
			and IsPedInAnyVehicle(PlayerPedId(), false))
		and not disableRadioAnim then
		return true
	end
	return false
end

RegisterCommand('+radiotalk', function()
	if GetConvarInt('voice_enableRadios', 1) ~= 1 then return end
	if isDead() then return end
	if not isRadioEnabled() then return end
	if not radioPressed then
		if radioChannel > 0 then
			logger.info('[radio] Start broadcasting, update targets and notify server.')
			addVoiceTargets(getRadioTransmitTargets(), callData)
			TriggerServerEvent('pma-voice:setTalkingOnRadio', true)
			radioPressed = true
			local shouldPlayAnimation = isRadioAnimEnabled()
			playMicClicks(true)
			local dict = radioAnim.dict
			local anim = radioAnim.anim
			if shouldPlayAnimation then
				RequestAnimDict(dict)
			end
			CreateThread(function()
				TriggerEvent("pma-voice:radioActive", true)
				setVoiceState("radioActive", true, true);
				local checkFailed = false
				while radioPressed do
					local ped = PlayerPedId()
					if radioChannel < 0 or isDead() or not isRadioEnabled() or (GetConvarBool("voice_disableRadioWhenShooting", false) and IsPedShooting(ped)) then
						checkFailed = true
						break
					end
					if shouldPlayAnimation and HasAnimDictLoaded(dict) then
						if not IsEntityPlayingAnim(ped, dict, anim, 3) then
							TaskPlayAnim(ped, dict, anim, 8.0, 2.0, -1, 50, 2.0, false,
								false,
							false)
						end
					end
					SetControlNormal(0, 249, 1.0)
					SetControlNormal(1, 249, 1.0)
					SetControlNormal(2, 249, 1.0)
					Wait(0)
				end


				if checkFailed then
					logger.info("Canceling radio talking as the checks have failed.")
					ExecuteCommand("-radiotalk")
				end
				if shouldPlayAnimation then
					RemoveAnimDict(dict)
				end
			end)
		else
			logger.info("Player tried to talk but was not on a radio channel")
		end
	end
end, false)

RegisterCommand('-radiotalk', function()
	if radioPressed then
		radioPressed = false
		MumbleClearVoiceTargetPlayers(voiceTarget)
		addVoiceTargets(callData)
		TriggerEvent("pma-voice:radioActive", false)
		setVoiceState("radioActive", false, true);
		playMicClicks(false)
		if GetConvarInt('voice_enableRadioAnim', 1) == 1 then
			StopAnimTask(PlayerPedId(), radioAnim.dict, radioAnim.anim, -4.0)
		end
		TriggerServerEvent('pma-voice:setTalkingOnRadio', false)
	end
end, false)
if gameVersion == 'fivem' then
	RegisterKeyMapping('+radiotalk', 'Talk over Radio', 'keyboard', GetConvar('voice_defaultRadio', 'LMENU'))
end

local function setRadioTalkAnim(dict, anim)
    type_check({dict, "string"}, {anim, "string"})
    if not DoesAnimDictExist(dict) then
      return error(("Dict: %s did not exist"):format(dict))
    end
    radioAnim.dict = dict
    radioAnim.anim = anim
end

exports('setRadioTalkAnim', setRadioTalkAnim)

RegisterNetEvent('pma-voice:clSetPlayerRadio', function(channel)
	if GetConvarInt('voice_enableRadios', 1) ~= 1 then return end
	if radioPressed and radioChannel ~= channel then ExecuteCommand('-radiotalk') end
	radioChannel = channel
	refreshRadio()
end)

function handleRadioEnabledChanged()
	if radioPressed and not isRadioEnabled() then ExecuteCommand('-radiotalk') end
	refreshRadio()
end

local function addRadioDisableBit(bit)
	local curVal = LocalPlayer.state.disableRadio or 0
	curVal = curVal | bit
	setVoiceState("disableRadio", curVal, true)
end
exports("addRadioDisableBit", addRadioDisableBit)

local function removeRadioDisableBit(bit)
	local curVal = LocalPlayer.state.disableRadio or 0
	curVal = curVal & (~bit)
	setVoiceState("disableRadio", curVal, true)
end
exports("removeRadioDisableBit", removeRadioDisableBit)

