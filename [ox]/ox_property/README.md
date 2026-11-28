# ox_property

Native ox_core housing inspired by mani-housing's ownership, keys, interior and decoration workflow. Uses ox_lib context/input dialogs and ox_target interactions. This is a new implementation, not a complete port or database migration of mani-housing.

## Start

Start oxmysql, ox_lib, ox_core, ox_target and ox_inventory before ox_property; start ox_vehicledealer after it. The dealer manifest enforces its dependencies. `ensure [ox]` already exists in this server's resources.cfg.

Tables are created automatically in the configured oxmysql database. No SQL import is needed.

Administrators with `command` access (as in this server’s admins.cfg) can create properties. You can also grant only the dedicated property permission in server.cfg:

```cfg
add_ace group.admin ox_property.admin allow
```

Use `/propertycreate` outside at the intended entrance. Choose a name, purchase price and GTA interior. Use the ox_target eye or `/property` near the entrance to buy and enter. The owner can lock/unlock, grant/revoke keys by **character ID**, place/remove furniture inside and set a garage at their current position outside near the entrance. Position the garage clear of the entrance before selecting “Set garage here”. Garage vehicles must belong to the character using the garage. Storage is shared with keyholders. Furniture is included, capped at 50 props per house and placed at the player's feet and heading.

Houses, ownership, keys, locks, garages and furniture persist in `ox_properties`. Interiors use separate routing buckets. Do not use routing bucket range 10001+ for another resource without adjusting allocation in server.lua. Interiors are furnished GTA apartments/houses; no custom shell pack is required.

## Dealerships

The dealer's `ox_property_data` manifest entries register its five businesses automatically. Terminal imports are public while no owner/group is assigned. Other business management, stashes and stock are restricted to their owner or group. Set assignments in `config.lua`, then restart ox_property and ox_vehicledealer:

```lua
businesses = {
    ['ox_vehicledealer:premium_deluxe_motorsport'] = { owner = 1 },
    ['ox_vehicledealer:mosley_auto_service'] = { group = 'mechanic' },
},
```

Use an existing character ID or ox_core group name. Import purchases debit the buyer's character bank account; retail sales transfer to the displayed vehicle's owner. Wholesale exports credit the vehicle owner's bank account. Vehicle ownership remains per character. Generic management points show a configuration notice; they do not provide employee/bank management.

The resource provides the dealer's component, permissions, payment, storage and retrieval exports. Property permissions are `1` for owner/keyholder/group and `2` for customers. Server component actions verify distance, routing bucket, component type and permissions. Spawn selection is verified on the server for dealer operations.

## Checks and limits

Run `lua "[ox]/ox_property/tests/property_spec.lua"` from the resources directory. Syntax-check Lua files with `luac -p`. Build the dealer UI from `ox_vehicledealer/web` using `npx pnpm@8.15.9 install --frozen-lockfile` and `pnpm build`. Generated web/build files are included for deployment. The existing lockfile uses pnpm 8.

Verify creation, purchase, keys, locked entry, storage, garage storage/retrieval, furniture, restart persistence, import, showroom display, sale and export with two characters on a running FiveM server before production use. This environment cannot run those game tests. Shell placement, real-estate commissions, player resale offers, wardrobe integrations and mani-housing data migration are not implemented.

Business component zones display an `[E]` prompt and support both E and ox_target. The showroom lists displayed vehicles for customers on foot. `/propertycreate` checks `ox_property.admin` or `command.propertycreate` before showing the menu and rechecks it when saving. `ox_smallresources` supplies Inventory, Property and Hands up entries to the existing Z radial.

Dealer browser regression checks: `node "[ox]/ox_vehicledealer/web/tests/ui.cjs"` from the resources directory.
