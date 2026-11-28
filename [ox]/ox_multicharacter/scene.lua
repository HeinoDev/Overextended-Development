MulticharacterScene = { cams = {}, peds = {}, slots = {}, active = nil, interior = 0, token = 0 }

function MulticharacterScene:Destroy()
    self.token = self.token + 1
    if not next(self.cams) and not next(self.peds) and self.interior == 0 then return end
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
    if self.interior ~= 0 then UnpinInterior(self.interior) end
    self.interior = 0
    SetEntityVisible(PlayerPedId(), true, false)
end

function MulticharacterScene:Focus(slot)
    local target = self.cams[slot]
    if not target or self.active == slot then return end
    local from = self.active and self.cams[self.active]
    if from then
        SetCamActiveWithInterp(target, from, self.interpMs, 1, 1)
    else
        SetCamActive(target, true)
        RenderScriptCams(true, false, 0, true, true)
    end
    local spot = self.slots[slot].ped
    SetFocusPosAndVel(spot.x, spot.y, spot.z, 0.0, 0.0, 0.0)
    self.active = slot
end

function MulticharacterScene:Build(key, count, characters)
    self:Destroy()
    local def = OxCharacterScenes[key]
    if (def.requires and GetResourceState(def.requires) ~= 'started') or (def.slots and #def.slots < count) then
        def = OxCharacterScenes.rooftop
    end
    local function ground(x, y, z)
        RequestCollisionAtCoord(x, y, z)
        local deadline = GetGameTimer() + 3000
        repeat
            local found, height = GetGroundZFor_3dCoord(x, y, z + 2.0, false)
            if found then return height end
            Wait(0)
        until GetGameTimer() >= deadline
        return z - 1.0
    end
    self.slots = def.generate and def.generate(count, ground) or def.slots
    self.interpMs = def.interpMs or 1200
    local spot = self.slots[1].ped
    self.interior = GetInteriorAtCoords(spot.x, spot.y, spot.z)
    if self.interior ~= 0 then PinInteriorInMemory(self.interior) end
    SetEntityVisible(PlayerPedId(), false, false)
    local token = self.token
    for slot = 1, count do
        local slotDef = self.slots[slot]
        local pos, camera = slotDef.ped, slotDef.cam
        local rotation = camera.rotation or vector3(0.0, 0.0, 0.0)
        local cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', camera.coords.x, camera.coords.y, camera.coords.z,
            rotation.x, rotation.y, rotation.z, camera.fov or 40.0, false, 2)
        if camera.pointAt then PointCamAtCoord(cam, camera.pointAt.x, camera.pointAt.y, camera.pointAt.z) end
        ShakeCam(cam, 'HAND_SHAKE', 0.08)
        self.cams[slot] = cam
        local character = characters[slot]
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
    self:Focus(1)
end
