Locales["da"] = {
    UI = {
        modal = {
            save = { title = "Gem udseende", description = "Du vil stadig være grim" },
            exit = { title = "Afslut tilpasning", description = "Ingen ændringer bliver gemt" },
            accept = "Ja",
            decline = "Nej"
        },
        ped = { title = "Karakter", model = "Model" },
        headBlend = {
            title = "Arvelige træk",
            shape = { title = "Ansigt", firstOption = "Far", secondOption = "Mor", mix = "Blanding" },
            skin = { title = "Hud", firstOption = "Far", secondOption = "Mor", mix = "Blanding" },
            race = { title = "Afstamning", shape = "Form", skin = "Hud", mix = "Blanding" }
        },
        faceFeatures = {
            title = "Ansigtstræk",
            nose = {
                title = "Næse", width = "Bredde", height = "Højde", size = "Størrelse",
                boneHeight = "Næserygshøjde", boneTwist = "Næseryggens drejning", peakHeight = "Næsetippens højde"
            },
            eyebrows = { title = "Øjenbryn", height = "Højde", depth = "Dybde" },
            cheeks = { title = "Kinder", boneHeight = "Kindbenenes højde", boneWidth = "Kindbenenes bredde", width = "Bredde" },
            eyesAndMouth = { title = "Øjne og mund", eyesOpening = "Øjenåbning", lipsThickness = "Læbernes tykkelse" },
            jaw = { title = "Kæbe", width = "Bredde", size = "Størrelse" },
            chin = { title = "Hage", lowering = "Sænkning", length = "Længde", size = "Størrelse", hole = "Hagekløftens størrelse" },
            neck = { title = "Hals", thickness = "Tykkelse" }
        },
        headOverlays = {
            title = "Udseende",
            hair = { title = "Hår", style = "Frisure", color = "Farve", highlight = "Striber", texture = "Tekstur", fade = "Fade" },
            opacity = "Synlighed",
            style = "Stil",
            color = "Farve",
            secondColor = "Sekundær farve",
            blemishes = "Hudurenheder",
            beard = "Skæg",
            eyebrows = "Øjenbryn",
            ageing = "Aldring",
            makeUp = "Makeup",
            blush = "Rouge",
            complexion = "Hudtone",
            sunDamage = "Solskader",
            lipstick = "Læbestift",
            moleAndFreckles = "Modermærker og fregner",
            chestHair = "Brysthår",
            bodyBlemishes = "Hudurenheder på kroppen",
            eyeColor = "Øjenfarve"
        },
        components = {
            title = "Tøj", drawable = "Variant", texture = "Tekstur", mask = "Maske", upperBody = "Hænder",
            lowerBody = "Ben", bags = "Tasker og faldskærm", shoes = "Sko", scarfAndChains = "Tørklæder og kæder",
            shirt = "Trøje", bodyArmor = "Skudsikker vest", decals = "Mærker", jackets = "Jakker", head = "Hoved"
        },
        props = {
            title = "Tilbehør", drawable = "Variant", texture = "Tekstur", hats = "Hatte og hjelme",
            glasses = "Briller", ear = "Ører", watches = "Ure", bracelets = "Armbånd"
        },
        tattoos = {
            title = "Tatoveringer",
            items = {
                ZONE_TORSO = "Overkrop", ZONE_HEAD = "Hoved", ZONE_LEFT_ARM = "Venstre arm",
                ZONE_RIGHT_ARM = "Højre arm", ZONE_LEFT_LEG = "Venstre ben", ZONE_RIGHT_LEG = "Højre ben"
            },
            apply = "Anvend", delete = "Fjern", deleteAll = "Fjern alle tatoveringer", opacity = "Synlighed"
        }
    },
    outfitManagement = {
        title = "Administrer outfits", jobText = "Administrer joboutfits", gangText = "Administrer bandeoutfits"
    },
    cancelled = { title = "Tilpasning annulleret", description = "Udseendet blev ikke gemt" },
    outfits = {
        import = {
            title = "Indtast outfitkode", menuTitle = "Importer outfit", description = "Importer et outfit med en delingskode",
            name = { label = "Giv outfittet et navn", placeholder = "Et flot outfit", default = "Importeret outfit" },
            code = { label = "Outfitkode" },
            success = { title = "Outfit importeret", description = "Du kan nu tage outfittet på via outfitmenuen" },
            failure = { title = "Import mislykkedes", description = "Ugyldig outfitkode" }
        },
        generate = {
            title = "Generer outfitkode", description = "Generer en outfitkode til deling",
            failure = { title = "Noget gik galt", description = "Kunne ikke generere en kode til outfittet" },
            success = { title = "Outfitkode genereret", description = "Her er din outfitkode" }
        },
        save = {
            menuTitle = "Gem nuværende outfit", menuDescription = "Gem dit nuværende outfit som et %s-outfit",
            description = "Gem dit nuværende outfit", title = "Giv dit outfit et navn", managementTitle = "Outfitoplysninger",
            name = { label = "Outfitnavn", placeholder = "Et rigtig flot outfit" },
            gender = { label = "Køn", male = "Mand", female = "Kvinde" },
            rank = { label = "Minimumsrang" },
            failure = { title = "Kunne ikke gemme", description = "Der findes allerede et outfit med dette navn" },
            success = { title = "Gennemført", description = "Outfittet %s er gemt" }
        },
        update = {
            title = "Opdater outfit", description = "Gem dit nuværende tøj i et eksisterende outfit",
            failure = { title = "Opdatering mislykkedes", description = "Dette outfit findes ikke" },
            success = { title = "Gennemført", description = "Outfittet %s er opdateret" }
        },
        change = {
            title = "Skift outfit", description = "Vælg et af dine gemte %s-outfits", pDescription = "Vælg et af dine gemte outfits",
            failure = { title = "Noget gik galt", description = "Det outfit, du prøver at tage på, mangler et grundlæggende udseende" }
        },
        delete = {
            title = "Slet outfit", description = "Slet et gemt %s-outfit", mDescription = "Slet et af dine gemte outfits",
            item = { title = 'Slet "%s"', description = "Model: %s%s" },
            success = { title = "Gennemført", description = "Outfit slettet" }
        },
        manage = { title = "👔 | Administrer %s-outfits" }
    },
    jobOutfits = { title = "Arbejdstøj", description = "Vælg et af dine arbejdsoutfits" },
    menu = {
        returnTitle = "Tilbage", title = "Omklædningsrum", outfitsTitle = "Spilleroutfits", clothingShopTitle = "Tøjbutik",
        barberShopTitle = "Frisør", tattooShopTitle = "Tatovør", surgeonShopTitle = "Plastikkirurg"
    },
    clothing = {
        title = "Køb tøj - %d kr", titleNoPrice = "Skift tøj",
        options = { title = "👔 | Tøjbutik", description = "Vælg mellem et stort udvalg af tøj" },
        outfits = {
            title = "👔 | Outfits",
            civilian = { title = "Civilt outfit", description = "Tag dit eget tøj på" }
        }
    },
    commands = {
        reloadskin = {
            title = "Genindlæser din karakter",
            failure = { title = "Fejl", description = "Du kan ikke bruge reloadskin lige nu" }
        },
        clearstuckprops = {
            title = "Fjerner alle genstande, der er fastgjort til karakteren",
            failure = { title = "Fejl", description = "Du kan ikke bruge clearstuckprops lige nu" }
        },
        pedmenu = { title = "Åbn / giv adgang til tøjmenuen", failure = { title = "Fejl", description = "Spilleren er ikke online" } },
        joboutfits = { title = "Åbner menuen med joboutfits" },
        gangoutfits = { title = "Åbner menuen med bandeoutfits" },
        bossmanagedoutfits = { title = "Åbner menuen med outfits administreret af chefen" }
    },
    textUI = {
        clothing = "Tøjbutik - Pris: %d kr", barber = "Frisør - Pris: %d kr", tattoo = "Tatovør - Pris: %d kr",
        surgeon = "Plastikkirurg - Pris: %d kr", clothingRoom = "Omklædningsrum", playerOutfitRoom = "Outfits"
    },
    migrate = {
        success = { title = "Gennemført", description = "Migrering afsluttet. %s udseender migreret", descriptionSingle = "Udseende migreret" },
        skip = { title = "Information", description = "Udseende sprunget over" },
        typeError = { title = "Fejl", description = "Ugyldig type" }
    },
    purchase = {
        tattoo = {
            success = { title = "Gennemført", description = "Købte tatoveringen %s for %s kr" },
            failure = { title = "Kunne ikke påføre tatovering", description = "Du har ikke penge nok!" }
        },
        store = {
            success = { title = "Gennemført", description = "Gav %s kr til %s!" },
            failure = { title = "Snydeforsøg!", description = "Du havde ikke penge nok! Du forsøgte at snyde systemet!" }
        }
    }
}
