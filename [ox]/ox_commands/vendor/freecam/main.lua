local Wait = Citizen.Wait
local vector3 = vector3
local IsPauseMenuActive = IsPauseMenuActive
local GetSmartControlNormal = GetSmartControlNormal

local SETTINGS = _G.CONTROL_SETTINGS
local CONTROLS = _G.CONTROL_MAPPING

local function GetSpeedMultiplier()
  local fastNormal = GetSmartControlNormal(CONTROLS.MOVE_FAST)
  local slowNormal = GetSmartControlNormal(CONTROLS.MOVE_SLOW)

  local baseSpeed = SETTINGS.BASE_MOVE_MULTIPLIER
  local fastSpeed = 1 + ((SETTINGS.FAST_MOVE_MULTIPLIER - 1) * fastNormal)
  local slowSpeed = 1 + ((SETTINGS.SLOW_MOVE_MULTIPLIER - 1) * slowNormal)

  local frameMultiplier = GetFrameTime() * 60
  local speedMultiplier = baseSpeed * fastSpeed / slowSpeed

  return speedMultiplier * frameMultiplier
end

local function UpdateCamera()
  local vecX, vecY = GetFreecamMatrix()
  local vecZ = vector3(0, 0, 1)

  local pos = GetFreecamPosition()
  local rot = GetFreecamRotation()

  local speedMultiplier = GetSpeedMultiplier()

  local lookX = GetSmartControlNormal(CONTROLS.LOOK_X)
  local lookY = GetSmartControlNormal(CONTROLS.LOOK_Y)

  local moveX = GetSmartControlNormal(CONTROLS.MOVE_X)
  local moveY = GetSmartControlNormal(CONTROLS.MOVE_Y)
  local moveZ = GetSmartControlNormal(CONTROLS.MOVE_Z)

  local rotX = rot.x + (-lookY * SETTINGS.LOOK_SENSITIVITY_X)
  local rotZ = rot.z + (-lookX * SETTINGS.LOOK_SENSITIVITY_Y)
  local rotY = rot.y

  pos = pos + (vecX * moveX * speedMultiplier)
  pos = pos + (vecY * -moveY * speedMultiplier)
  pos = pos + (vecZ * moveZ * speedMultiplier)

  rot = vector3(rotX, rotY, rotZ)

  if pos ~= GetFreecamPosition() then
    SetFreecamPosition(pos)
  end

  SetFreecamRotation(rot)
end

function StartFreecamThread(entity, ped)
  CreateThread(function()
    while IsFreecamActive() do
      if not IsPauseMenuActive() then
        DisableAllControlActions(0)
        EnableControlAction(0, 199, true)
        EnableControlAction(0, 200, true)
        EnableControlAction(0, 245, true)
        EnableControlAction(0, 249, true)
        if entity and (not DoesEntityExist(entity) or PlayerPedId() ~= ped
            or entity ~= ped and GetPedInVehicleSeat(entity, -1) ~= ped) then
          SetFreecamActive(false)
          break
        end
        UpdateCamera()
        if entity then
          local coords = GetFreecamPosition()
          SetEntityCoordsNoOffset(entity, coords.x, coords.y, coords.z, false, false, false)
          SetEntityHeading(entity, GetFreecamRotation().z)
        end
      end
      Wait(0)
    end
  end)
  local function InstructionalButton(controlButton, text)
    ScaleformMovieMethodAddParamPlayerNameString(controlButton)
    BeginTextCommandScaleformString("STRING")
    AddTextComponentSubstringKeyboardDisplay(text)
    EndTextCommandScaleformString()
  end

  Citizen.CreateThread(function()
    local scaleform = RequestScaleformMovie("instructional_buttons")
    while not HasScaleformMovieLoaded(scaleform) do
      Wait(1)
    end
    BeginScaleformMovieMethod(scaleform, "CLEAR_ALL")
    EndScaleformMovieMethod()

    BeginScaleformMovieMethod(scaleform, "SET_CLEAR_SPACE")
    ScaleformMovieMethodAddParamInt(200)
    EndScaleformMovieMethod()

    BeginScaleformMovieMethod(scaleform, "SET_DATA_SLOT")
    ScaleformMovieMethodAddParamInt(0)
    InstructionalButton(GetControlInstructionalButton(0, CONTROLS.MOVE_FAST, true), "Faster")
    EndScaleformMovieMethod()

    BeginScaleformMovieMethod(scaleform, "SET_DATA_SLOT")
    ScaleformMovieMethodAddParamInt(1)
    InstructionalButton(GetControlInstructionalButton(0, CONTROLS.MOVE_SLOW, true), "Slower")
    EndScaleformMovieMethod()

    BeginScaleformMovieMethod(scaleform, "SET_DATA_SLOT")
    ScaleformMovieMethodAddParamInt(2)
    InstructionalButton(GetControlInstructionalButton(0, CONTROLS.MOVE_Y, true), "Fwd/Back")
    EndScaleformMovieMethod()

    BeginScaleformMovieMethod(scaleform, "SET_DATA_SLOT")
    ScaleformMovieMethodAddParamInt(3)
    InstructionalButton(GetControlInstructionalButton(0, CONTROLS.MOVE_X, true), "Left/Right")
    EndScaleformMovieMethod()

    BeginScaleformMovieMethod(scaleform, "SET_DATA_SLOT")
    ScaleformMovieMethodAddParamInt(4)
    InstructionalButton(GetControlInstructionalButton(0, CONTROLS.MOVE_Z[2], true), "Down")
    EndScaleformMovieMethod()

    BeginScaleformMovieMethod(scaleform, "SET_DATA_SLOT")
    ScaleformMovieMethodAddParamInt(5)
    InstructionalButton(GetControlInstructionalButton(0, CONTROLS.MOVE_Z[1], true), "Up")
    EndScaleformMovieMethod()

    BeginScaleformMovieMethod(scaleform, "DRAW_INSTRUCTIONAL_BUTTONS")
    EndScaleformMovieMethod()

    BeginScaleformMovieMethod(scaleform, "SET_BACKGROUND_COLOUR")
    ScaleformMovieMethodAddParamInt(0)
    ScaleformMovieMethodAddParamInt(0)
    ScaleformMovieMethodAddParamInt(0)
    ScaleformMovieMethodAddParamInt(80)
    EndScaleformMovieMethod()

    while IsFreecamActive() do
      DrawScaleformMovieFullscreen(scaleform, 255, 255, 255, 255, 0)
      Wait(0)
    end

    SetScaleformMovieAsNoLongerNeeded(scaleform)
  end)
end

AddEventHandler('onResourceStop', function(resourceName)
  if resourceName == GetCurrentResourceName() then
    SetFreecamActive(false)
  end
end)
