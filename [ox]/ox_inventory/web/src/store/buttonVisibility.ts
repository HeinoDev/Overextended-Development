type SlotIndex = number;
type ButtonIndex = number;
type Side = 'left' | 'right';
type ButtonVis = Record<ButtonIndex, boolean>;
type SlotVis = Record<SlotIndex, ButtonVis>;
const state = {
    left: {} as SlotVis,
    right: {} as SlotVis,
};
function normalizeButtons(val: unknown, oneBased = true): ButtonVis | null {
    if (!val)
        return null;
    if (Array.isArray(val)) {
        const out: ButtonVis = {};
        val.forEach((flag, idx) => {
            if (typeof flag === 'boolean')
                out[(oneBased ? idx + 1 : idx) as ButtonIndex] = flag;
        });
        return Object.keys(out).length ? out : null;
    }
    if (typeof val === 'object') {
        const out: ButtonVis = {};
        for (const k in val as Record<string, unknown>) {
            const bi = Number(k);
            const flag = (val as any)[k];
            if (Number.isFinite(bi) && typeof flag === 'boolean')
                out[bi] = flag;
        }
        return Object.keys(out).length ? out : null;
    }
    return null;
}
function normalizePatch(input: unknown): {
    map: SlotVis;
    clears: number[];
} {
    const map: SlotVis = {};
    const clears: number[] = [];
    if (Array.isArray(input)) {
        input.forEach((slotVal, idx) => {
            const slot = (idx + 1) as SlotIndex;
            const btnMap = normalizeButtons(slotVal, true);
            if (btnMap)
                map[slot] = btnMap;
            else
                clears.push(slot);
        });
        return { map, clears };
    }
    if (input && typeof input === 'object') {
        for (const k in input as Record<string, unknown>) {
            const slot = Number(k) as SlotIndex;
            const slotVal = (input as any)[k];
            const btnMap = normalizeButtons(slotVal, true);
            if (btnMap)
                map[slot] = btnMap;
            else
                clears.push(slot);
        }
        return { map, clears };
    }
    return { map, clears };
}
export function mergeButtonsVis(side: Side, patch: unknown) {
    const bag = state[side];
    const { map, clears } = normalizePatch(patch);
    for (const slot of clears) {
        delete bag[slot];
    }
    for (const k in map) {
        const slot = Number(k) as SlotIndex;
        bag[slot] = map[slot];
    }
}
export function setButtonsVis(initial?: {
    left?: unknown;
    right?: unknown;
}) {
    state.left = {};
    state.right = {};
    if (initial?.left)
        mergeButtonsVis('left', initial.left);
    if (initial?.right)
        mergeButtonsVis('right', initial.right);
}
export function clearButtonsVis() {
    state.left = {};
    state.right = {};
}
export function getSlotVis(side: Side, slot: number) {
    return state[side][slot] || null;
}
export function getLeftSlotVis(slot: number) {
    return getSlotVis('left', slot);
}
