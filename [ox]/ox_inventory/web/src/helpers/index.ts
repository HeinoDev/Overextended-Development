import { Inventory, InventoryType, ItemData, Slot, SlotWithItem, State } from '../typings';
import { isEqual } from 'lodash';
import { store } from '../store';
import { Items } from '../store/items';
import { imagepath } from '../store/imagepath';
import { fetchNui } from '../utils/fetchNui';
export const canPurchaseItem = (item: Slot, inventory: {
    type: Inventory['type'];
    groups: Inventory['groups'];
}) => {
    if (inventory.type !== 'shop' || !isSlotWithItem(item))
        return true;
    if (item.count !== undefined && item.count === 0)
        return false;
    if (item.grade === undefined || !inventory.groups)
        return true;
    const leftInventory = store.getState().inventory.leftInventory;
    if (!leftInventory.groups)
        return false;
    const reqGroups = Object.keys(inventory.groups);
    if (Array.isArray(item.grade)) {
        for (let i = 0; i < reqGroups.length; i++) {
            const reqGroup = reqGroups[i];
            if (leftInventory.groups[reqGroup] !== undefined) {
                const playerGrade = leftInventory.groups[reqGroup];
                for (let j = 0; j < item.grade.length; j++) {
                    const reqGrade = item.grade[j];
                    if (playerGrade === reqGrade)
                        return true;
                }
            }
        }
        return false;
    }
    else {
        for (let i = 0; i < reqGroups.length; i++) {
            const reqGroup = reqGroups[i];
            if (leftInventory.groups[reqGroup] !== undefined) {
                const playerGrade = leftInventory.groups[reqGroup];
                if (playerGrade >= item.grade)
                    return true;
            }
        }
        return false;
    }
};
export const isSlotWithItem = (slot: Slot, strict: boolean = false): slot is SlotWithItem => (slot.name !== undefined && slot.weight !== undefined) ||
    (strict && slot.name !== undefined && slot.count !== undefined && slot.weight !== undefined);
export const canStack = (sourceSlot: Slot, targetSlot: Slot) => sourceSlot.name === targetSlot.name && isEqual(sourceSlot.metadata, targetSlot.metadata);
export const findAvailableSlot = (item: Slot, data: ItemData, items: Slot[]) => {
    if (!data.stack)
        return items.find((target) => target.name === undefined);
    const stackableSlot = items.find((target) => target.name === item.name && isEqual(target.metadata, item.metadata));
    return stackableSlot || items.find((target) => target.name === undefined);
};
export const getTargetInventory = (state: State, sourceType: Inventory['type'], targetType?: Inventory['type']): {
    sourceInventory: Inventory;
    targetInventory: Inventory;
} => ({
    sourceInventory: sourceType === InventoryType.PLAYER ? state.leftInventory : state.rightInventory,
    targetInventory: targetType
        ? targetType === InventoryType.PLAYER
            ? state.leftInventory
            : state.rightInventory
        : sourceType === InventoryType.PLAYER
            ? state.rightInventory
            : state.leftInventory,
});
export const itemDurability = (metadata: any, curTime: number) => {
    if (metadata?.durability === undefined)
        return;
    let durability = metadata.durability;
    if (durability > 100 && metadata.degrade)
        durability = ((metadata.durability - curTime) / (60 * metadata.degrade)) * 100;
    if (durability < 0)
        durability = 0;
    return durability;
};
export const getTotalWeight = (items: Inventory['items']) => items.reduce((totalWeight, slot) => (isSlotWithItem(slot) ? totalWeight + slot.weight : totalWeight), 0);
export const isContainer = (inventory: Inventory) => inventory.type === InventoryType.CONTAINER;
export const getItemData = async (itemName: string) => {
    const resp: ItemData | null = await fetchNui('getItemData', itemName);
    if (resp?.name) {
        Items[itemName] = resp;
        return resp;
    }
};
const parseMetadataImageUrl = (value: unknown) => {
    if (typeof value !== 'string' || !/^(https?|nui):\/\/[^/?#\\\s]/i.test(value) || /[\\\u0000-\u001f\u007f]/.test(value))
        return;
    try {
        const url = new URL(value);
        if (!url.hostname || url.username || url.password)
            return;
        if (url.protocol === 'nui:' && (url.port || !url.pathname || url.pathname === '/'))
            return;
        return url.href.replace(/['"()]/g, (character) => `%${character.charCodeAt(0).toString(16)}`);
    }
    catch {
        return;
    }
};
export const getItemUrl = (item: string | SlotWithItem) => {
    const isObj = typeof item === 'object';
    if (isObj) {
        if (!item.name)
            return;
        const metadata = item.metadata;
        const imageUrl = parseMetadataImageUrl(metadata?.imageurl);
        if (imageUrl)
            return imageUrl;
        const image = metadata?.image;
        if (typeof image === 'string' && image) {
            const filename = /\.(png|webp|jpe?g|gif|svg|avif)$/i.test(image) ? image : `${image}.png`;
            return `${imagepath}/${filename}`;
        }
    }
    const itemName = isObj ? (item.name as string) : item;
    const itemData = Items[itemName];
    if (!itemData)
        return `${imagepath}/${itemName}.png`;
    if (itemData.image)
        return itemData.image;
    itemData.image = `${imagepath}/${itemName}.png`;
    return itemData.image;
};
