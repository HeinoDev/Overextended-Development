ImportBlacklist = {
    avenger2 = true,
    minitank = true,
    rcbandito = true,
    ruiner3 = true,
    seasparrow3 = true,
}

DealerConfig = {
    testDriveSeconds = 60,
    commissionPercent = 5,
    financeDepositPercent = 30,
    financeInterestPercent = 10,
    financePayments = 12,
    financeInterval = 86400,
    deliveryPickup = { x = 825.7, y = -2982.3, z = 5.9, w = 90.0 },
    deliveryTruck = 'benson',
    starterModels = { 'blista', 'sultan', 'baller' },
}

function DealerMoney(amount)
    if GetConvar('ox:locale', 'en') == 'da' then
        return ('%s kr.'):format(lib.math.groupdigits(amount, '.'))
    end
    return ('$%s'):format(lib.math.groupdigits(amount))
end

function DealerAdmin(source)
    return IsPlayerAceAllowed(source, 'ox_vehicledealer.admin') or IsPlayerAceAllowed(source, 'command.dealercreator')
end

function DealerPosition(point)
    return vec3(point.x, point.y, point.z)
end

function DealerFinanceTerms(price)
    local deposit = math.floor((price * DealerConfig.financeDepositPercent + 99) / 100)
    local balance = math.floor(((price - deposit) * (100 + DealerConfig.financeInterestPercent) + 99) / 100)
    return deposit, balance, math.floor((balance + DealerConfig.financePayments - 1) / DealerConfig.financePayments)
end
