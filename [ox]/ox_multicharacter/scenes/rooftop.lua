OxCharacterScenes = OxCharacterScenes or {}

local CENTER = vector4(-75.0, -818.5, 326.2, 180.0)
local SPACING = 1.8
local CAM_DISTANCE = 3.4
local CAM_HEIGHT = 0.15
local POINT_AT_HEIGHT = -0.05
local PED_ROOT_HEIGHT = 1.0

local EMOTES = {
    "WORLD_HUMAN_STAND_MOBILE",
    "WORLD_HUMAN_SMOKING",
    "WORLD_HUMAN_HANG_OUT_STREET",
    "WORLD_HUMAN_DRINKING",
    "WORLD_HUMAN_GUARD_STAND",
}

local function headingVectors(heading)
    local rad = math.rad(heading)
    return vector3(-math.sin(rad), math.cos(rad), 0.0), vector3(math.cos(rad), math.sin(rad), 0.0)
end

OxCharacterScenes["rooftop"] = {
    label = "Maze Bank-taget",
    hidden = vector3(CENTER.x, CENTER.y, CENTER.z),
    weather = { hour = 21, minute = 0, type = "CLEAR" },
    interpMs = 1100,
    generate = function(count, findGroundZ)
        local forward, right = headingVectors(CENTER.w)
        local slots = {}

        for slot = 1, count do
            local base = vector3(CENTER.x, CENTER.y, CENTER.z) - right * ((slot - (count + 1) / 2) * SPACING)
            local root = vector3(base.x, base.y, findGroundZ(base.x, base.y, base.z) + PED_ROOT_HEIGHT)

            slots[slot] = {
                ped = vector4(root.x, root.y, root.z, CENTER.w),
                scenario = EMOTES[(slot - 1) % #EMOTES + 1],
                cam = {
                    coords = root + forward * CAM_DISTANCE + vector3(0.0, 0.0, CAM_HEIGHT),
                    pointAt = root + vector3(0.0, 0.0, POINT_AT_HEIGHT),
                    fov = 38.0,
                },
            }
        end

        return slots
    end,
}
