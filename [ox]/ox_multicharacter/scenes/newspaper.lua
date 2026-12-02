local bench = vector4(-604.82, -926.32, 23.88, 181.1)
local scenarios = { 'WORLD_HUMAN_STAND_MOBILE', 'WORLD_HUMAN_SMOKING', 'WORLD_HUMAN_STAND_IMPATIENT' }

NewspaperScene = {
    spawn = vector4(-602.74, -927.65, 23.86, 179.5),
    slot = function(index, character)
        if index == 1 and character then
            return {
                ped = bench,
                anim = { dict = 'timetable@ron@ig_3_couch', clip = 'base' },
                cam = vector3(bench.x + 1.5, bench.y - 3.4, bench.z + 0.83),
                target = vector3(bench.x, bench.y, bench.z - 0.1),
            }
        end

        local ped = vector4(bench.x + 2.2 * math.max(1, index - 1), bench.y - (character and 0.65 or 1.75), 23.86, bench.w)
        return {
            ped = ped,
            scenario = character and scenarios[(index - 2) % #scenarios + 1] or nil,
            cam = vector3(ped.x + 1.4, ped.y - 3.3, ped.z + 0.65),
            target = vector3(ped.x, ped.y, ped.z + 0.1),
        }
    end,
}
