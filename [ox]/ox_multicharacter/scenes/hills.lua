OxCharacterScenes = OxCharacterScenes or {}

local LOOKOUT = { dict = "random@street_race", clip = "_car_b_lookout" }

OxCharacterScenes["hills"] = {
    label = "Vinewood Hills",
    hidden = vector3(-1704.42, 488.35, 129.08),
    weather = { hour = 11, minute = 30, type = "EXTRASUNNY" },
    interpMs = 1700,
    slots = {
        {
            ped = vector4(-1665.8, 494.66, 128.88, 359.54),
            anim = LOOKOUT,
            vehicle = vector4(-1664.71, 492.63, 128.15, 0.0),
            cam = { coords = vector3(-1666.46, 498.37, 129.04), rotation = vector3(-1.45, 0.0, -160.3), fov = 30.0 },
        },
        {
            ped = vector4(-1669.85, 492.46, 128.88, 359.47),
            anim = LOOKOUT,
            vehicle = vector4(-1668.68, 490.47, 128.15, 0.0),
            cam = { coords = vector3(-1670.87, 496.15, 129.03), rotation = vector3(-1.13, 0.0, -155.14), fov = 30.0 },
        },
        {
            ped = vector4(-1674.01, 489.89, 128.88, 359.54),
            anim = LOOKOUT,
            vehicle = vector4(-1672.82, 488.21, 128.15, 0.0),
            cam = { coords = vector3(-1675.01, 493.9, 129.02), rotation = vector3(-1.13, 0.0, -155.14), fov = 30.0 },
        },
        {
            ped = vector4(-1678.39, 488.57, 128.88, 0.0),
            anim = LOOKOUT,
            vehicle = vector4(-1677.24, 486.41, 128.15, 0.0),
            cam = { coords = vector3(-1679.28, 491.92, 129.02), rotation = vector3(-1.13, 0.0, -155.14), fov = 30.0 },
        },
        {
            ped = vector4(-1682.61, 486.42, 128.88, 359.47),
            anim = LOOKOUT,
            vehicle = vector4(-1681.5, 484.32, 128.15, 0.0),
            cam = { coords = vector3(-1683.49, 489.81, 129.02), rotation = vector3(-1.13, 0.0, -155.14), fov = 30.0 },
        },
    },
}
