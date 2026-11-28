import InventoryComponent from './components/inventory';
import { clearButtonsVis } from './store/buttonVisibility';
import useNuiEvent from './hooks/useNuiEvent';
import { Items } from './store/items';
import { Locale } from './store/locale';
import { setImagePath } from './store/imagepath';
import { setupInventory } from './store/inventory';
import { Inventory } from './typings';
import { useAppDispatch } from './store';
import { debugData } from './utils/debugData';
import DragPreview from './components/utils/DragPreview';
import { fetchNui } from './utils/fetchNui';
import { useDragDropManager } from 'react-dnd';
import KeyPress from './components/utils/KeyPress';
import type { ItemButton } from './typings/item';
debugData([
    {
        action: 'setupInventory',
        data: {
            leftInventory: {
                id: 'test',
                type: 'player',
                slots: 50,
                label: 'Inventar',
                weight: 3000,
                maxWeight: 5000,
                items: [
                    {
                        slot: 1,
                        name: 'iron',
                        weight: 3000,
                        metadata: {
                            label: 'Jern',
                            ammo: 3,
                            mustard: '60%',
                            ketchup: '30%',
                            mayo: '10%',
                        },
                        count: 5,
                    },
                    { slot: 2, name: 'powersaw', weight: 0, count: 1, metadata: { label: 'Sav', durability: 75 } },
                    { slot: 3, name: 'copper', weight: 100, count: 12, metadata: { label: 'Kobber' } },
                    {
                        slot: 4,
                        name: 'water',
                        weight: 100,
                        count: 1,
                        metadata: { label: 'Vand', description: 'En flaske vand' },
                    },
                    { slot: 5, name: 'water', weight: 100, count: 1, metadata: { label: 'Vand' } },
                    {
                        slot: 6,
                        name: 'backwoods',
                        weight: 100,
                        count: 1,
                        metadata: {
                            label: 'Russian Cream',
                            imageurl: 'https://i.imgur.com/2xHhTTz.png',
                        },
                    },
                ],
            },
            rightInventory: {
                id: 'shop',
                type: 'container',
                slots: 5000,
                label: 'På jorden',
                weight: 3000,
                maxWeight: 5000,
                items: [
                    {
                        slot: 1,
                        name: 'lockpick',
                        weight: 500,
                        price: 300,
                        metadata: {
                            label: 'Dirk',
                            description: 'En simpel dirk til almindelige låse',
                        },
                    },
                ],
                placeholderItems: [
                    {
                        slot: 3,
                        name: 'lockpick',
                        weight: 500,
                        price: 300,
                        metadata: {
                            label: 'Dirk',
                            description: 'En simpel dirk til almindelige låse',
                        },
                    },
                ],
            },
        },
    },
]);
const App: React.FC = () => {
    const dispatch = useAppDispatch();
    const manager = useDragDropManager();
    useNuiEvent<{
        locale: {
            [key: string]: string;
        };
        items: typeof Items;
        leftInventory: Inventory;
        imagepath: string;
    }>('init', ({ locale, items, leftInventory, imagepath }) => {
        for (const name in locale)
            Locale[name] = locale[name];
        for (const name in items)
            Items[name] = items[name];
        setImagePath(imagepath);
        dispatch(setupInventory({ leftInventory }));
    });
    fetchNui('uiLoaded', {});
    useNuiEvent('closeInventory', () => {
        clearButtonsVis();
        manager.dispatch({ type: 'dnd-core/END_DRAG' });
    });
    useNuiEvent<{
        name: string;
        buttons: ItemButton[];
    }>('registerItemButtons', ({ name, buttons }) => {
        if (!name || !buttons?.length)
            return;
        if (!Items[name])
            return;
        const entry = Items[name]!;
        entry.buttons = (entry.buttons ?? []).concat(buttons);
    });
    useNuiEvent<{
        name: string;
        ids: string[];
    }>('unregisterItemButtons', ({ name, ids }) => {
        const entry = Items[name]!;
        if (!entry || !entry.buttons)
            return;
        entry.buttons = entry.buttons.filter(b => b.id !== undefined && !ids.includes(b.id));
    });
    return (<div className="app-wrapper">
      <InventoryComponent />
      <DragPreview />
      <KeyPress />
    </div>);
};
addEventListener("dragstart", function (event) {
    event.preventDefault();
});
export default App;
