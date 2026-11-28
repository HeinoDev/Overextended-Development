import { Slot } from './slot';
export enum InventoryType {
    PLAYER = 'player',
    SHOP = 'shop',
    CONTAINER = 'container'
}
export type Inventory = {
    id: string;
    type: string;
    slots: number;
    items: Slot[];
    placeholderItems?: Slot[];
    maxWeight?: number;
    label?: string;
    groups?: Record<string, number>;
};
