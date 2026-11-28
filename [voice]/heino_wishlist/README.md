# heino_wishlist

Standalone Danish wishlist app for sd-phone, based on Samuels-Development/sd-phone-app-templates (Svelte 5 / JavaScript template).

Add `ensure heino_wishlist` after `ensure sd-phone` in server.cfg. If the server already ensures the whole `[voice]` folder, the manifest dependency starts sd-phone first. Restart the resource after installing it; no frontend build is required.

Requires sd-phone, ox_lib and oxmysql. Three `heino_wishlist_*` InnoDB tables are created automatically using the existing oxmysql connection. The database account needs CREATE permission. Lists belong to the equipped phone number returned by sd-phone’s server-side `getPhoneNumber` export; changing number gives a different wishlist identity.

Create lists, add/edit/delete wishes with title, price, image URL, product URL and note, rename/delete lists, share a code, join a friend's list, reserve/unreserve wishes and leave shared lists. Reservations are hidden from list owners. Anyone holding a share code can join that list. Product links are copied rather than opened inside the game. Images load from supplied HTTP(S) URLs; no product scraping or external account integration is included.

The interface follows Ønskeskyen's cloud/pastel visual direction and core wishlist flow. It is an independent FiveM implementation, not a verified pixel-for-pixel replica of the signed-in service. No connection to real Ønskeskyen accounts or commercial catalogues.

Run `npm install` and `npm run dev` in `ui/` to preview the interface. Run `npm run build` after UI changes; the resource loads the included `ui/dist` build. Saving uses the real server only; browser preview does not fabricate persistence.

Checks from this folder:

```
npm --prefix ui run build
luac -p client.lua
luac -p server.lua
luac -p fxmanifest.lua
lua tests/server_test.lua
```

The mock server test checks access restrictions, reservation conflict handling and input validation. Verify registration, typing, database persistence across restart, sharing between two phone numbers and secret reservations on a running FiveM server.

Choose Classic, Warm or Midnight in Min profil → Tema. The theme names follow Ønskeskyen; palettes are local approximations. Preferences are saved on this device. Motion respects reduced-motion settings.

Open a list → Del liste → AirShare to choose a nearby player in sd-phone’s share sheet; their phone must be open. The recipient must accept through sd-phone before the list is added under Venner. Existing list codes still work for sharing at a distance. Reservations remain hidden from the owner.

This integration adds `getNearbyShareTargets`, `requestAirShare` and `registerAirShareHandler` server exports to sd-phone. Restart sd-phone first, then heino_wishlist after installing these changes. Frontend bundles are already rebuilt; source changes require `npm run build` in each resource’s frontend folder.

Profile pictures: Min profil → Skift profilbillede. Wishlist covers: open your own list → Skift listebillede. Wish forms also accept uploads. Choose PNG, JPG or WebP (up to 10 MB); images are resized to at most 768 pixels and saved in the resource database with a 512 KiB encoded limit. Existing HTTP(S) image links remain supported. The first restart upgrades the wishes image column, so the database user needs ALTER permission as well as CREATE.

Phones without an assigned number use the loaded ox_core character (`character:<charId>`) as the wishlist identity. Existing numbered phones retain their number-based identity. Installing/changing a SIM switches identity as before.

UI regression check (uses the adjacent sd-phone frontend’s Playwright installation and Microsoft Edge): `node tests/ui_test.mjs`.

Players must create an Ønskeskyen account when they first open the app. The account is tied to the existing wishlist identity (phone number, or ox_core character when no number is available); it does not use a password. Existing lists and profile pictures remain available after registration. The greeting uses the ox_core character’s first name.
