OxCharacterScenes = OxCharacterScenes or {}

OxCharacterScenes["apartment"] = {
    label = "Lejlighed",
    hidden = vector3(-907.96, -432.55, 120.20),
    weather = { hour = 23, minute = 30, type = "THUNDER" },
    interpMs = 1700,
    slots = {
        {
            ped = vector4(-909.45, -437.29, 120.2, 59.22),
            anim = { dict = "timetable@ron@ig_3_couch", clip = "base" },
            cam = { coords = vector3(-912.41, -437.62, 120.31), rotation = vector3(-4.66, 0.0, -77.16), fov = 30.0 },
        },
        {
            ped = vector4(-907.85, -443.02, 120.2, 25.89),
            scenario = "WORLD_HUMAN_LEANING",
            cam = { coords = vector3(-908.29, -441.47, 120.67), rotation = vector3(-3.84, 0.0, -152.88), fov = 43.0 },
        },
        {
            ped = vector4(-916.95, -446.41, 120.2, 113.61),
            anim = { dict = "anim@amb@carmeet@checkout_engine@", clip = "female_c_idle_d" },
            cam = { coords = vector3(-915.24, -448.22, 120.89), rotation = vector3(-4.6, 0.0, 62.86), fov = 33.5 },
        },
        {
            ped = vector4(-916.23, -442.78, 120.23, 337.9),
            anim = { dict = "misscarsteal4@actor", clip = "actor_berating_loop" },
            cam = { coords = vector3(-918.72, -441.05, 120.81), rotation = vector3(-5.35, 0.0, -115.15), fov = 33.5 },
        },
        {
            ped = vector4(-915.62, -440.87, 120.23, 164.32),
            anim = { dict = "missheistdockssetup1leadinoutig_1", clip = "lsdh_ig_1_argue_wade" },
            cam = { coords = vector3(-917.05, -441.25, 120.68), rotation = vector3(-5.17, 0.0, -86.61), fov = 80.0 },
        },
    },
}
