MulticharacterScene = { cams = {}, peds = {}, slots = {}, token = 0 }

function MulticharacterScene:Destroy()
    self.token = self.token + 1
    if not next(self.cams) then return end
    for _, cam in pairs(self.cams) do
        SetCamActive(cam, false)
        DestroyCam(cam, false)
    end
    for _, ped in pairs(self.peds) do
        if DoesEntityExist(ped) then DeleteEntity(ped) end
    end
    self.cams, self.peds, self.slots, self.active = {}, {}, {}, nil
    RenderScriptCams(false, false, 0, true, true)
    ClearFocus()
    SetEntityVisible(PlayerPedId(), true, false)
end

function MulticharacterScene:Focus(slot)
    local target = self.cams[slot]
    if not target or self.active == slot then return end
    local from = self.active and self.cams[self.active]
    if from then
        SetCamActiveWithInterp(target, from, 1200, 1, 1)
    else
        SetCamActive(target, true)
        RenderScriptCams(true, false, 0, true, true)
    end
    local spot = self.slots[slot].ped
    SetFocusPosAndVel(spot.x, spot.y, spot.z, 0.0, 0.0, 0.0)
    self.active = slot
end

function MulticharacterScene:Build(count, characters)
    self:Destroy()
    local token = self.token
    for slot = 1, count do
        local character = characters[slot]
        local slotDef = NewspaperScene.slot(slot, character)
        self.slots[slot] = slotDef
        local pos, camera, target = slotDef.ped, slotDef.cam, slotDef.target
        local cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', camera.x, camera.y, camera.z,
            0.0, 0.0, 0.0, 45.0, false, 2)
        PointCamAtCoord(cam, target.x, target.y, target.z)
        self.cams[slot] = cam
        local model = lib.requestModel(character and character.gender == 'female' and 'mp_f_freemode_01' or 'mp_m_freemode_01')
        local ped = CreatePed(4, model, pos.x, pos.y, pos.z, pos.w, false, false)
        SetModelAsNoLongerNeeded(model)
        if DoesEntityExist(ped) then
            self.peds[slot] = ped
            SetPedDefaultComponentVariation(ped)
            SetEntityCoordsNoOffset(ped, pos.x, pos.y, pos.z, false, false, false)
            SetEntityHeading(ped, pos.w)
            SetEntityVisible(ped, true, false)
            ResetEntityAlpha(ped)
            FreezeEntityPosition(ped, true)
            SetEntityInvincible(ped, true)
            SetBlockingOfNonTemporaryEvents(ped, true)
            SetPedCanRagdoll(ped, false)
            if slotDef.scenario then
                TaskStartScenarioInPlace(ped, slotDef.scenario, 0, true)
            elseif slotDef.anim then
                CreateThread(function()
                    RequestAnimDict(slotDef.anim.dict)
                    local deadline = GetGameTimer() + 10000
                    while not HasAnimDictLoaded(slotDef.anim.dict) and GetGameTimer() < deadline and self.token == token do Wait(10) end
                    if self.token ~= token then return end
                    if HasAnimDictLoaded(slotDef.anim.dict) and DoesEntityExist(ped) then
                        TaskPlayAnim(ped, slotDef.anim.dict, slotDef.anim.clip, 8.0, -8.0, -1, 1, 0.0, false, false, false)
                        RemoveAnimDict(slotDef.anim.dict)
                    end
                end)
            end
        end
    end
    SetEntityVisible(PlayerPedId(), false, false)
    self:Focus(1)
end
