# UI defaults

Use these rules for interfaces in this resources folder unless the user gives different instructions.

## Style

Keep layouts compact and leave the game visible. Use small surfaces around information that needs contrast. Use the installed ox_lib Mantine components and theme tokens. Use Roboto, the dark palette, theme spacing, subtle shadows, and consistent radii. Read ox:primaryColor and ox:primaryShade for accents. Use accents for active controls and navigation. Keep borders subtle and consistent around the whole surface.

Write plain labels with familiar words. Leave out decorative badges, dot separators, filler headings, and repeated explanations. Show only information relevant to the current state. Use white text, including secondary labels, and keep it readable over bright and dark scenes. Use 6px corners for small cards and inputs. Display money in kr.

## Motion

Animate both opening and closing. Use a short fade with at most 4 to 6 pixels of movement. Default to 180 milliseconds when opening and 160 to 180 milliseconds when closing. Keep closing content mounted until its exit finishes. Disable interaction as soon as closing starts. Fast repeated toggles must settle in the latest requested state.

Animate switches and active states in both directions. Keep speed and gear updates immediate. Preserve their DOM nodes and apply no motion while driving. Avoid perpetual pulses, bouncing, or animation that moves nearby content. Respect prefers-reduced-motion with immediate state changes.

## Layout and behavior

Use consistent spacing and alignment. Respect safe zones and screen aspect ratios. Anchor minimap overlays to the actual map rectangle. Allow long text to wrap or truncate deliberately. Keep chat authors, messages, prefixes, and command suggestions aligned. Reset inherited chat indentation and textarea spacing explicitly.

Use Escape and a visible close control for menus. Give NUI focus only to interactive menus and release it when they close or the resource stops. Persist user settings. Keep hidden HUD elements from intercepting input.

## Checks

Build frontend assets with Bun. Check Lua syntax and inspect opening, closing, repeated toggles, long text, narrow screens, and reduced motion. Check native minimap positioning and route instructions in FiveM before considering those behaviors verified.
