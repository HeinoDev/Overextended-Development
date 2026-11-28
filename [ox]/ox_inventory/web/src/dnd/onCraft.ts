import { store } from '../store';
import { DragSource, DropTarget } from '../typings';
import { fetchNui } from '../utils/fetchNui';

export const onCraft = (source: DragSource, target: DropTarget) => {
    const { inventory } = store.getState();
    if (source.inventory !== 'crafting' || target.inventory !== 'player') return;
    return fetchNui('craftItem', {
        fromSlot: source.item.slot,
        toSlot: target.item.slot,
        count: Math.max(1, Math.floor(inventory.itemAmount || 1)),
    });
};
