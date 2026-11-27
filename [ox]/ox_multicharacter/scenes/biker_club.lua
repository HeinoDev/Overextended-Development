OxCharacterScenes = OxCharacterScenes or {}

OxCharacterScenes["biker_club"] = {
    label = "Bikerklub",
    requires = "bob74_ipl",
    hidden = vector3(1014.15, -3169.15, -34.96),
    weather = { hour = 23, minute = 30, type = "CLEAR" },
    interpMs = 1700,
    slots = {
        {
            ped = vector4(998.65, -3170.12, -34.08, 6.44),
            anim = { dict = "amb@prop_human_bum_shopping_cart@male@idle_a", clip = "idle_c" },
            cam = { coords = vector3(998.54, -3168.05, -33.67), rotation = vector3(1.26, 0.0, -165.29), fov = 60.0 },
        },
        {
            ped = vector4(999.83, -3167.34, -34.08, 305.31),
            anim = { dict = "amb@world_human_drinking@beer@male@idle_a", clip = "idle_a" },
            prop = { model = "prop_amb_beer_bottle", bone = 28422, offset = vector3(0.0, 0.0, 0.06), rotation = vector3(0.0, 15.0, 0.0) },
            cam = { coords = vector3(1001.24, -3166.45, -33.64), rotation = vector3(-2.52, 0.0, 133.16), fov = 52.5 },
        },
        {
            ped = vector4(1005.75, -3165.09, -33.63, 276.33),
            anim = { dict = "timetable@ron@ig_3_couch", clip = "base" },
            cam = { coords = vector3(1007.56, -3164.73, -33.54), rotation = vector3(-8.31, 0.0, 106.77), fov = 43.0 },
        },
        {
            ped = vector4(1006.37, -3167.51, -34.08, 327.75),
            scenario = "WORLD_HUMAN_STAND_MOBILE",
            cam = { coords = vector3(1008.23, -3166.39, -33.52), rotation = vector3(-3.15, 0.0, 124.97), fov = 35.0 },
        },
        {
            ped = vector4(1007.75, -3168.12, -33.63, 3.09),
            anim = { dict = "timetable@tracy@sleep@", clip = "base" },
            cam = { coords = vector3(1008.53, -3166.48, -34.37), rotation = vector3(1.57, 0.0, 165.67), fov = 40.5 },
        },
    },
}
