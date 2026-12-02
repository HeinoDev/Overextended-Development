Config = {}

Config.TraphouseDebug = false
Config.MinimumCops = 0
Config.PoliceJobs = { 'police' }
Config.Cooldown = 60

Config.Items = {
    FrontDoor = { Name = 'gang-keychain', Chance = 100 },
    Vault = { Name = 'safecracker', Chance = 100 },
}

Config.Blip = {
    Enable = false,
    Coordinates = vector3(505.84, -1817.38, 28.90),
    Sprite = 40,
    Display = 4,
    Scale = 0.6,
    Colour = 1,
    Name = 'Vagos Traphouse',
}

Config.Point = {
    coords = vector3(505.84, -1817.38, 28.90),
    distance = 15.0,
}

Config.FrontDoor = {
    coords = vector3(500.20, -1813.54, 29.11),
    radius = 1.5,
    distance = 3.0,
    Doorlock = {
        name = 'traphouse-front',
        coords = vector3(499.658630, -1813.166260, 28.997145),
        heading = 140,
        model = 1413743677,
        maxDistance = 2,
        groups = { police = 0 },
        state = 1,
    },
}

Config.Interior = {
    model = 'stashhouse3_shell',
    origin = vector3(505.84, -1817.38, -65.0),
    entrance = vector4(505.87, -1812.25, -66.92, 178.0),
    outside = vector4(500.20, -1813.54, 29.11, 140.0),
}

local function inside(x, y, z, heading)
    local origin = Config.Interior.origin
    return vector4(origin.x + x, origin.y + y, origin.z + z, heading)
end

Config.Hacking = {
    FrontDoor = { Enable = true, difficulty = { 'easy', 'medium' } },
    Object = { Enable = true, difficulty = { 'easy', 'medium' } },
    Vault = { Enable = true, difficulty = { 'medium', 'medium', 'hard' } },
    inputs = { 'w', 'a', 's', 'd' },
}

Config.Actions = {
    FrontDoor = {
        duration = { 10000, 15000 },
        label = 'progress.lockpicking',
        anim = { dict = 'anim@amb@clubhouse@tutorial@bkr_tut_ig3@', clip = 'machinic_loop_mechandplayer', flag = 16 },
    },
    Object = {
        duration = { 2000, 4000 },
        label = 'progress.collecting',
        anim = { dict = 'anim@scripted@player@mission@tun_table_grab@gold@heeled@', clip = 'grab', flag = 16 },
    },
    Vault = {
        duration = { 5000, 10000 },
        label = 'progress.cracking_vault',
        anim = { dict = 'mini@safe_cracking', clip = 'dial_turn_anti_fast', flag = 16 },
    },
    Guard = {
        duration = { 1000, 1000 },
        label = 'progress.collecting',
        anim = { dict = 'pickup_object', clip = 'pickup_low', flag = 16 },
    },
}

Config.PoliceAlert = {
    title = 'Traphouse Robbery',
    description = '10-31H · Suspects reported entering a traphouse.',
    sprite = 310,
    duration = 60000,
}

Config.OpenedVaultModel = 'h4_prop_h4_safe_01b'

Config.Props = {
    [1] = {
        model = 'bkr_prop_money_wrapped_01',
        coords = inside(1.4, 4.65, -1.95, -110),
        rotation = vector3(0.0, 0.0, 0.0),
        item = {name = 'money', min = 400, max = 1000},
        label = 'objects.grab_money',
    },
    [2] = {
        model = 'prop_drug_package_02',
        coords = inside(-1.65, 4.05, -1.95, 50),
        rotation = vector3(0.0, 0.0, 0.0),
        item = {name = 'coke_brick', min = 1, max = 3},
        label = 'objects.grab_package',
    },
    [3] = {
        model = 'w_sb_microsmg',
        coords = inside(-1.55, 2.95, -1.95, 0),
        rotation = vector3(90, -10, 50.0),
        item = {name = 'WEAPON_MICROSMG', min = 1, max = 1},
        label = 'objects.grab_weapon',
    },
    [4] = {
        model = 'xm3_prop_xm3_bag_coke_01a',
        coords = inside(1.85, 2.9, -1.23, 0),
        rotation = vector3(285, 0.0, 0.0),
        item = {name = 'cokebaggy', min = 4, max = 6},
        distance = 0.1,
        adjustY = 0.1,
        label = 'objects.grab_coke_baggy',
    },
    [5] = {
        model = 'xm3_prop_xm3_bag_coke_01a',
        coords = inside(1.85, 3.12, -1.23, -80),
        rotation = vector3(285, 0.0, 0.0),
        item = {name = 'cokebaggy', min = 4, max = 6},
        distance = 0.1,
        adjustX = 0.08,
        label = 'objects.grab_coke_baggy',
    },
    [6] = {
        model = 'xm3_prop_xm3_bag_coke_01a',
        coords = inside(1.55, 3.1, -1.23, 250),
        rotation = vector3(285, 0.0, 0.0),
        item = {name = 'cokebaggy', min = 4, max = 6},
        distance = 0.1,
        adjustX = 0.08,
        label = 'objects.grab_coke_baggy',
    },
    [7] = {
        model = 'h4_prop_h4_safe_01a',
        coords = inside(1.4, -4.7, -2.01, 20),
        rotation = vector3(0.0, 0.0, 0.0),
        distance = 1.0,
        label = 'objects.crack_open_vault',
        adjustZ = 0.9,
        vault = true,
    },
    [8] = {
        model = 'prop_cs_documents_01',
        coords = inside(1.4, -4.7, -1.05, 0),
        rotation = vector3(0.0, 0.0, 0.0),
        item = {name = 'yachtcodes', min = 1, max = 1},
        label = 'objects.grab_document',
    },
    [9] = {
        model = 'bkr_prop_coke_cutblock_01',
        coords = inside(1.72, -3.72, -1.95, -50),
        rotation = vector3(0.0, 0.0, 0.0),
        item = {name = 'coke_brick', min = 1, max = 2},
        label = 'objects.grab_coke_brick',
    },
    [10] = {
        model = 'prop_cs_cashenvelope',
        coords = inside(1.05, -4.65, -1.05, -70),
        rotation = vector3(0.0, 0.0, 0.0),
        item = {name = 'money', min = 1000, max = 5000},

        label = 'objects.grab_cash',
    },
    [11] = {
        model = 'hei_prop_drug_statue_box_01',
        coords = inside(0.6, -4.92, -1.96, -10),
        rotation = vector3(0.0, 0.0, 0.0),
        item = {name = 'statue_box', min = 1, max = 1},
        label = 'objects.grab_statue',
        adjustZ = 0.2,
    },
    [12] = {
        model = 'ch_prop_gold_bar_01a',
        coords = inside(1.68, -4.66, -1.05, -65),
        rotation = vector3(0.0, 0.0, 0.0),
        item = {name = 'goldbar', min = 3, max = 5},
        label = 'objects.grab_gold',
    },
    [13] = {
        model = 'prop_drug_package_02',
        coords = inside(-1.38, 1.65, -1.95, -80),
        rotation = vector3(0.0, 0.0, 0.0),
        item = {name = 'coke_brick', min = 1, max = 3},
        label = 'objects.grab_package',
    },
    [14] = {
        model = 'bkr_prop_coke_cutblock_01',
        coords = inside(-1.55, 0.42, -1.95, 20),
        rotation = vector3(0.0, 0.0, 0.0),
        item = {name = 'coke_brick', min = 1, max = 2},
        label = 'objects.grab_coke_brick',
    },
    [15] = {
        model = 'w_pi_pistol50',
        coords = inside(1.65, 0.85, -1.95, 0),
        rotation = vector3(-90, 10, 0.0),
        item = {name = 'WEAPON_PISTOL50', min = 1, max = 1},
        label = 'objects.grab_weapon',
    },
    [16] = {
        model = 'ch_prop_gold_bar_01a',
        coords = inside(1.68, -0.75, -1.95, 0),
        rotation = vector3(0.0, 0.0, 0.0),
        item = {name = 'goldbar', min = 1, max = 3},
        label = 'objects.grab_gold_bar',
    },
    [17] = {
        model = 'p_watch_06',
        coords = inside(-1.5, -0.92, -1.95, -30),
        rotation = vector3(0.0, 0.0, 0.0),
        item = {name = 'rolex', min = 1, max = 1},
        label = 'objects.grab_watch',
    },
    [18] = {
        model = 'prop_cash_pile_02',
        coords = inside(-1.53, -2, -1.95, 57),
        rotation = vector3(0.0, 0.0, 0.0),
        item = {name = 'money', min = 400, max = 1000},

        label = 'objects.grab_cash',
    },
    [19] = {
        model = 'prop_cash_pile_02',
        coords = inside(1.6, -2.48, -1.95, -40),
        rotation = vector3(0.0, 0.0, 0.0),
        item = {name = 'money', min = 400, max = 1000},

        label = 'objects.grab_cash',
    },
    [20] = {
        model = 'w_me_bat',
        coords = inside(-1.6, -3.12, -1.95, -120),
        rotation = vector3(-15.0, 0.0, 0.0),
        item = {name = 'WEAPON_BAT', min = 1, max = 1},
        distance = 0.5,
        adjustZ = 0.5,
        label = 'objects.grab_bat',
    },
    [21] = {
        model = 'p_watch_06',
        coords = inside(-1.3, -4.15, -1.95, -110),
        rotation = vector3(0.0, 0.0, 0.0),
        item = {name = 'rolex', min = 1, max = 1},
        label = 'objects.grab_watch',
    },
    [22] = {
        model = 'h4_prop_h4_cash_stack_02a',
        coords = inside(-1.53, -4.92, -1.95, -40),
        rotation = vector3(0.0, 0.0, 0.0),
        item = {name = 'money', min = 1000, max = 3000},

        label = 'objects.grab_money',
    },
}

Config.EnableGuards = true

Config.PedParameters = {
    Ped = {"csb_ballasog", "g_m_y_ballasout_01", "g_f_y_ballas_01", "ig_ballasog"},
    Health = 300,
    Weapon = {"WEAPON_PISTOL", "WEAPON_SMG"},
    MinArmor = 50,
    MaxArmor = 100,
    Headshots = false,
    CombatAbility = 100,
    Accuracy = 60,
    CombatRange = 2,
    CombatMovement = 2,
    CanRagdoll = true
}

Config.Guards = {
    coords = {
        inside(-0.75, 2.0, -1.92, 0.0),
        inside(0.65, 0.0, -1.92, 0.0),
        inside(-0.70, -2.45, -1.92, 0.0),
        inside(0.25, -4.0, -1.92, 0.0),
    }
}

Config.EnableLooting = true

Config.GuardRewards = {
    weaponChance = 60,
    itemRange = {min = 2, max = 3},
    PistolRewards = {
        items = {"WEAPON_HEAVYPISTOL", "WEAPON_PISTOL", "WEAPON_PISTOL_MK2"},
        chance = 37,
        isGunReward = true
    },
    RareRewards = {
        items = {"WEAPON_ASSAULTRIFLE", "WEAPON_COMPACTRIFLE", "WEAPON_MG"},
        chance = 15,
        isGunReward = true
    },
    SMGRewards = {
        items = {"WEAPON_ASSAULTSMG", "WEAPON_MINISMG", "WEAPON_COMBATPDW"},
        chance = 32,
        isGunReward = true
    },
    ShotgunRewards = {
        items = {"WEAPON_SAWNOFFSHOTGUN", "WEAPON_PUMPSHOTGUN", "WEAPON_DBSHOTGUN"},
        chance = 25,
        isGunReward = true
    },
    AmmoRewards = {
        items = {"ammo-45", "ammo-shotgun", "ammo-rifle", "ammo-9"},
        chance = 45,
        amount = {min = 1, max = 2}
    },
    MedicRewards = {
        items = {"bandage", "revivekit"},
        chance = 45,
        amount = {min = 1, max = 2}
    },
}
