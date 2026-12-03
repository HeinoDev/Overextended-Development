local floor = math.floor
local vector3 = vector3
local SetCamRot = SetCamRot
local IsCamActive = IsCamActive
local SetCamCoord = SetCamCoord
local SetFocusPosAndVel = SetFocusPosAndVel
local LockMinimapAngle = LockMinimapAngle
local LockMinimapPosition = LockMinimapPosition

local _internal_camera = nil
local noclip

local _internal_pos = nil
local _internal_rot = nil
local _internal_vecX = nil
local _internal_vecY = nil
local _internal_vecZ = nil

local function GetInitialCameraPosition()
  if _G.CAMERA_SETTINGS.KEEP_POSITION and _internal_pos then
    return _internal_pos
  end

  return GetGameplayCamCoord()
end

local function GetInitialCameraRotation()
  if _G.CAMERA_SETTINGS.KEEP_ROTATION and _internal_rot then
    return _internal_rot
  end

  local rot = GetGameplayCamRot(0)
  return vector3(rot.x, 0.0, rot.z)
end

function GetFreecamPosition()
  return _internal_pos
end

function SetFreecamPosition(pos)

  SetFocusPosAndVel(pos.x, pos.y, pos.z, 0.0, 0.0, 0.0)
  LockMinimapPosition(pos.x, pos.y)
  SetCamCoord(_internal_camera, pos.x, pos.y, pos.z)

  _internal_pos = pos
end

function GetFreecamRotation()
  return _internal_rot
end

function SetFreecamRotation(rot)
  rot = vector3(Clamp(rot.x, -90.0, 90.0), rot.y % 360, rot.z % 360)

  if _internal_rot ~= rot then
    local vecX, vecY, vecZ = EulerToMatrix(rot.x, rot.y, rot.z)

    LockMinimapAngle(floor(rot.z))
    SetCamRot(_internal_camera, rot.x, rot.y, rot.z, 2)

    _internal_rot  = rot
    _internal_vecX = vecX
    _internal_vecY = vecY
    _internal_vecZ = vecZ
  end
end

local function SetFreecamFov(fov)
  fov = Clamp(fov, 0.0, 90.0)
  SetCamFov(_internal_camera, fov)
end

function GetFreecamMatrix()
  return _internal_vecX,
      _internal_vecY,
      _internal_vecZ,
      _internal_pos
end

function IsFreecamActive()
  return _internal_camera ~= nil and IsCamActive(_internal_camera)
end

function SetFreecamActive(active, entity)
  if active == IsFreecamActive() then
    return
  end

  local enableEasing = _G.CAMERA_SETTINGS.ENABLE_EASING
  local easingDuration = _G.CAMERA_SETTINGS.EASING_DURATION

  if active then
    if entity then
      noclip = {
        entity = entity,
        collision = not GetEntityCollisionDisabled(entity),
        frozen = IsEntityPositionFrozen(entity),
      }
      FreezeEntityPosition(entity, true)
      SetEntityCollision(entity, false, false)
    end
    _internal_camera = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)

    SetFreecamFov(_G.CAMERA_SETTINGS.FOV)
    SetFreecamPosition(entity and GetEntityCoords(entity) or GetInitialCameraPosition())
    local rotation = GetInitialCameraRotation()
    _internal_rot = nil
    SetFreecamRotation(rotation)
    TriggerEvent('freecam:onEnter')
    StartFreecamThread(entity, PlayerPedId())
  else
    if not noclip then LocalPlayer.state:set('freecamCooldown', GetGameTimer() + 15000, false) end
    if noclip and DoesEntityExist(noclip.entity) then
      SetEntityCollision(noclip.entity, noclip.collision, true)
      FreezeEntityPosition(noclip.entity, noclip.frozen)
    end
    noclip = nil
    DestroyCam(_internal_camera, false)
    _internal_camera = nil
    ClearFocus()
    UnlockMinimapPosition()
    UnlockMinimapAngle()
    TriggerEvent('freecam:onExit')
    SetGameplayCamRelativeHeading(0)
  end

  RenderScriptCams(active, enableEasing, easingDuration, true, true)
end
