local volumes = { radio = true, call = true, click_on = true, click_off = true }
RegisterNetEvent('pma-voice:setState', function(key, value)
    if type(key) ~= 'string' then return end
    if volumes[key] then
        if type(value) ~= 'number' or value ~= value or value < 0 or value > 100 then return end
    elseif key == 'voiceIntent' then
        if GetConvarInt('voice_allowSetIntent', 1) ~= 1 or (value ~= 'speech' and value ~= 'music') then return end
    elseif key == 'radioActive' then
        if type(value) ~= 'boolean' or (value and (Player(source).state.radioChannel or 0) == 0) then return end
    elseif key == 'disableRadio' then
        if type(value) ~= 'number' or value < 0 or value > 255 or value % 1 ~= 0 then return end
    elseif key == 'proximity' then
        if type(value) ~= 'table' or type(value.index) ~= 'number' or not Cfg.voiceModes[value.index] then return end
        if type(value.distance) ~= 'number' or value.distance ~= value.distance or value.distance < 0 or value.distance > 1000 then return end
        value = { index = value.index, distance = value.distance, mode = value.mode == 'Custom' and 'Custom' or Cfg.voiceModes[value.index][2] }
    else
        return
    end
    Player(source).state:set(key, value, true)
end)
