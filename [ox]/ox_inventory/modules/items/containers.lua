local containers = {}

local function arrayToSet(tbl)
	local size = #tbl
	local set = table.create(0, size)

	for i = 1, size do
		set[tbl[i]] = true
	end

	return set
end

local function normalizeFilter(filter, name)
	if not filter then return end

	local kind = table.type(filter)
	if kind == 'array' then return arrayToSet(filter) end
	if kind == 'hash' then return filter end
	if kind == 'empty' then return {} end

	TypeError(name, 'table', type(filter))
end

local function setContainerProperties(itemName, properties)
	local blacklist = normalizeFilter(properties.blacklist, 'blacklist')
	local whitelist = normalizeFilter(properties.whitelist, 'whitelist')

	containers[itemName] = {
		size = { properties.slots, properties.maxWeight },
		blacklist = blacklist,
		whitelist = whitelist,
	}
end

exports('setContainerProperties', setContainerProperties)

setContainerProperties('paperbag', {
	slots = 5,
	maxWeight = 1000,
	blacklist = { 'testburger' }
})

setContainerProperties('pizzabox', {
	slots = 5,
	maxWeight = 1000,
	whitelist = { 'pizza' }
})

return containers
