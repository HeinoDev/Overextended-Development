local config = require 'config'
local state = require 'client.state'
local utils = require 'client.utils'
local stations = loadfile('data.stations')()

if config.showBlips == 2 then
    for station in pairs(stations) do utils.createBlip(station) end
elseif config.showBlips == 1 then
    CreateThread(function()
        local nearest, blip

        while true do
            local coords = GetEntityCoords(cache.ped)
            local closest, distance

            for station in pairs(stations) do
                local currentDistance = #(coords - station)

                if not distance or currentDistance < distance then
                    closest, distance = station, currentDistance
                end
            end

            if closest ~= nearest then
                if blip then RemoveBlip(blip) end
                nearest = closest
                blip = closest and utils.createBlip(closest)
            end

            Wait(7500)
        end
    end)
end

if config.ox_target then return end

---@param point CPoint
local function nearbyStation(point)
	if point.currentDistance > 15 then return end

	local pumps = point.pumps
	local pumpDistance

	for i = 1, #pumps do
		local pump = pumps[i]
		pumpDistance = #(cache.coords - pump)

		if pumpDistance <= 3 then
			state.nearestPump = pump

			repeat
				local playerCoords = GetEntityCoords(cache.ped)
				pumpDistance = #(playerCoords - pump)

				if cache.vehicle then
					DisplayHelpTextThisFrame('fuelLeaveVehicleText', false)
				elseif not state.isFueling then
					local vehicleInRange = state.lastVehicle and DoesEntityExist(state.lastVehicle) and
						#(GetEntityCoords(state.lastVehicle) - playerCoords) <= 3

					if vehicleInRange then
						DisplayHelpTextThisFrame('fuelHelpText', false)
					elseif config.petrolCan.enabled then
						DisplayHelpTextThisFrame('petrolcanHelpText', false)
					end
				end

				Wait(0)
			until pumpDistance > 3

			state.nearestPump = nil

			return
		end
	end
end

for station, pumps in pairs(stations) do
	lib.points.new({
		coords = station,
		distance = 60,
		nearby = nearbyStation,
		pumps = pumps,
	})
end
