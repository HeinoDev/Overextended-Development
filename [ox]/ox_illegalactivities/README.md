# ox_illegalactivities

Garage theft and hands-on chopshop contracts adapted from the supplied `redirect-garageheist` and `redirect-chopshop` resources. The originals are unchanged.

Requires `ox_core`, `ox_lib`, `ox_inventory`, `ox_target`, and OneSync. The existing `ensure [ox]` loads this resource on the next server start. To start it separately, run `ensure ox_illegalactivities` after its dependencies.

## Gameplay

- **Garage contact:** Sandy Shores airfield, `1744.99, 3322.25, 41.18`. Bring a lockpick. Investigate three possible garages and hack their doors. Pick the target car's lock, drive over 80 km/h, press **G**, and complete the tracker skill check using **E** while continuing to drive. Return the stopped vehicle to the contact and use third eye to deliver it. Payment uses `black_money`, scaled by vehicle condition.
- **Chopshop contact:** `2052.06, 3196.81, 45.19`. Accept a target, pick its lock, bring it back, and use third eye at the contact to begin dismantling. Exit the vehicle and target each wheel, front door, hood, and trunk. All eight parts must be removed to earn `scrapmetal`.
- **Wheel minigame:** select the highlighted bolt in a five-point star pattern, hold **Space** or the on-screen button, then release inside the blue torque window. Three mistakes fail the attempt. **Esc** cancels; a failed attempt can be retried. Other panels use Ox skill checks followed by a cancellable repair animation.
- Contacts also allow contract cancellation. Unclaimed rewards survive reconnects and resource restarts; make inventory space and collect them at the same contact.

`config.lua` controls locations, vanilla vehicle models, rewards, tool requirements, police group names, and cooldowns. Defaults preserve the source contact locations, garage reward range, 20-minute garage cooldown, and one-minute chopshop cooldown. The default tool and rewards already exist in this server's inventory.

Police groups receive alarm markers and ten-second tracker updates until the garage car's tracker is removed. This uses Ox group membership directly and needs no external dispatch resource.

The compact version uses solo contracts and parked chopshop targets. External teams, skill-tree perks, XP ladders, timed car ownership/storage, custom vehicle packs, and the original ESX integrations are omitted. No database migration or additional runtime package is needed. Only the server writes replicated state bags.

## Checks

From this resource directory:

```text
lua tests/server_test.lua
node --test tests/wheel.test.js
luac -p config.lua
luac -p server.lua
luac -p client.lua
```

The tests mock FiveM and inventory APIs; they do not replace live driving, garage-door geometry, animation, streaming, or multiplayer testing.
