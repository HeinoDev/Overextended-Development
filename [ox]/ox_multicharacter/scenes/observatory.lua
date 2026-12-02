OxCharacterScenes = OxCharacterScenes or {}

local center = vector4(-425.5, 1123.5, 325.9, 345.0)
local scenarios = {
    'WORLD_HUMAN_HANG_OUT_STREET',
    'WORLD_HUMAN_STAND_MOBILE',
    'WORLD_HUMAN_SMOKING',
    'WORLD_HUMAN_GUARD_STAND',
}

OxCharacterScenes.observatory = {
    interpMs = 1200,
    generate = function(count, findGroundZ)
        local angle = math.rad(center.w)
        local forward = vector3(-math.sin(angle), math.cos(angle), 0.0)
        local right = vector3(math.cos(angle), math.sin(angle), 0.0)
        local slots = {}

        for slot = 1, count do
            local base = vector3(center.x, center.y, center.z) + right * ((slot - (count + 1) / 2) * 2.2)
            local root = vector3(base.x, base.y, findGroundZ(base.x, base.y, base.z) + 1.0)
            slots[slot] = {
                ped = vector4(root.x, root.y, root.z, center.w),
                scenario = scenarios[(slot - 1) % #scenarios + 1],
                cam = {
                    coords = root + forward * 3.8 + right * 0.55 + vector3(0.0, 0.0, 0.25),
                    pointAt = root + vector3(0.0, 0.0, 0.05),
                    fov = 38.0,
                },
            }
        end

        return slots
    end,
}
