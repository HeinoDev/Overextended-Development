# Character selection UI

Svelte 5 and JavaScript, built with Vite. The resource serves the included `dist/` output; Node.js is only required when editing the UI.

From this directory:

```
npm install
npm run dev
npm test
```

`npm test` builds the production UI and runs DOM integration checks against that bundle. Use `npm run build` after changing source files, then restart `ox_multicharacter` and reconnect to check it in FiveM.

The UI starts hidden and transparent. Lua controls visibility through `characters:show` and `characters:hide`; NUI requests retain the `ready`, `focus`, and `play` callbacks. A plain browser remains hidden until it receives a `characters:show` message.
