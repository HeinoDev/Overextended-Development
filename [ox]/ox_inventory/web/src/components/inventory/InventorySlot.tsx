import React, { useCallback, useRef } from 'react';
import { DragSource, Inventory, InventoryType, Slot, SlotWithItem } from '../../typings';
import { useDrag, useDragDropManager, useDrop } from 'react-dnd';
import { useAppDispatch } from '../../store';
import WeightBar from '../utils/WeightBar';
import { onDrop } from '../../dnd/onDrop';
import { onBuy } from '../../dnd/onBuy';
import { onCraft } from '../../dnd/onCraft';
import { Items } from '../../store/items';
import { canPurchaseItem, getItemUrl, isSlotWithItem } from '../../helpers';
import { onUse } from '../../dnd/onUse';
import useNuiEvent from '../../hooks/useNuiEvent';
import { ItemsPayload } from '../../reducers/refreshSlots';
import { closeTooltip, openTooltip } from '../../store/tooltip';
import { openContextMenu } from '../../store/contextMenu';
import { useMergeRefs } from '@floating-ui/react';
interface SlotProps {
    inventoryId: Inventory['id'];
    inventoryType: Inventory['type'];
    inventoryGroups: Inventory['groups'];
    item: Slot;
    isPlaceholder?: boolean;
}
const InventorySlot: React.ForwardRefRenderFunction<HTMLDivElement, SlotProps> = ({ item, inventoryId, inventoryType, inventoryGroups, isPlaceholder = false }, ref) => {
    const manager = useDragDropManager();
    const dispatch = useAppDispatch();
    const timerRef = useRef<number | null>(null);
    const canDrag = useCallback(() => {
        if (isPlaceholder)
            return false;
        return canPurchaseItem(item, { type: inventoryType, groups: inventoryGroups });
    }, [item, inventoryType, inventoryGroups, isPlaceholder]);
    const [{ isDragging }, drag] = useDrag<DragSource, void, {
        isDragging: boolean;
    }>(() => ({
        type: 'SLOT',
        collect: (monitor) => ({
            isDragging: monitor.isDragging(),
        }),
        item: () => !isPlaceholder && isSlotWithItem(item, inventoryType !== InventoryType.SHOP && inventoryType !== 'crafting')
            ? {
                inventory: inventoryType,
                item: {
                    name: item.name,
                    slot: item.slot,
                },
                image: item.name && `url(${JSON.stringify(getItemUrl(item))})`,
            }
            : null,
        canDrag,
    }), [inventoryType, item, isPlaceholder]);
    const [{ isOver, canDrop }, drop] = useDrop<DragSource, void, {
        isOver: boolean;
        canDrop: boolean;
    }>(() => ({
        accept: 'SLOT',
        collect: (monitor) => ({
            isOver: monitor.isOver(),
            canDrop: monitor.canDrop(),
        }),
        drop: (source) => {
            dispatch(closeTooltip());
            switch (source.inventory) {
                case InventoryType.SHOP:
                    onBuy(source, { inventory: inventoryType, item: { slot: item.slot } });
                    break;
                case 'crafting':
                    onCraft(source, { inventory: inventoryType, item: { slot: item.slot } });
                    break;
                default:
                    onDrop(source, { inventory: inventoryType, item: { slot: item.slot } });
                    break;
            }
        },
        canDrop: (source) => (source.item.slot !== item.slot || source.inventory !== inventoryType) &&
            inventoryType !== InventoryType.SHOP && inventoryType !== 'crafting',
    }), [inventoryType, item]);
    useNuiEvent('refreshSlots', (data: {
        items?: ItemsPayload | ItemsPayload[];
    }) => {
        if (!isDragging && !data.items)
            return;
        if (!Array.isArray(data.items))
            return;
        const itemSlot = data.items.find((dataItem) => dataItem.item.slot === item.slot && dataItem.inventory === inventoryId);
        if (!itemSlot)
            return;
        manager.dispatch({ type: 'dnd-core/END_DRAG' });
    });
    const connectRef = (element: HTMLDivElement) => drag(drop(element));
    const handleContext = (event: React.MouseEvent<HTMLDivElement>) => {
        if (isPlaceholder)
            return;
        event.preventDefault();
        if (inventoryType !== 'player' || !isSlotWithItem(item))
            return;
        dispatch(openContextMenu({ item, coords: { x: event.clientX, y: event.clientY } }));
    };
    const handleClick = (event: React.MouseEvent<HTMLDivElement>) => {
        if (isPlaceholder)
            return;
        dispatch(closeTooltip());
        if (timerRef.current)
            clearTimeout(timerRef.current);
        if (event.ctrlKey && isSlotWithItem(item) && inventoryType !== 'shop') {
            onDrop({ item: item, inventory: inventoryType });
        }
        else if (event.altKey && isSlotWithItem(item) && inventoryType === 'player') {
            onUse(item);
        }
    };
    const refs = useMergeRefs([connectRef, ref]);
    const baseFilter = !canPurchaseItem(item, { type: inventoryType, groups: inventoryGroups }) ? 'brightness(80%) grayscale(100%)' : undefined;
    const entry = isSlotWithItem(item) ? item : undefined;
    const image = item.name && getItemUrl(item as SlotWithItem);
    return (<div ref={refs} onContextMenu={handleContext} onClick={handleClick} className={`inventory-slot${isOver && canDrop ? ' is-drop-target' : ''}${isPlaceholder ? ' inventory-slot--placeholder' : ''}`} data-placeholder={isPlaceholder ? 'true' : 'false'} style={{ filter: baseFilter, opacity: isDragging ? 0.4 : isPlaceholder ? 0.8 : 1 }} aria-disabled={isPlaceholder || undefined}>
      <div className="inventory-slot-card" onMouseEnter={() => {
            if (!entry || isPlaceholder || manager.getMonitor().isDragging())
                return;
            timerRef.current = window.setTimeout(() => dispatch(openTooltip({ item: entry, inventoryType })), 500);
        }} onMouseLeave={() => {
            dispatch(closeTooltip());
            if (timerRef.current)
                clearTimeout(timerRef.current);
            timerRef.current = null;
        }}>
        {entry && !isPlaceholder ? (<>
            <div className="inventory-slot-header">
              {inventoryType !== 'shop' && inventoryType !== 'crafting' && entry.weight > 0 && (<span className="slot-weight">
                  {entry.weight >= 1000
                    ? `${(entry.weight / 1000).toLocaleString('da-DK', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}kg`
                    : `${entry.weight.toLocaleString('da-DK')}g`}
                </span>)}
              <div className="inventory-slot-header-right">
                {entry.count > 0 && <span className="slot-count">{entry.count.toLocaleString('da-DK')}x</span>}
                {entry.price !== undefined && (<span className="slot-price">
                    {entry.price.toLocaleString('da-DK')}{!entry.currency || entry.currency === 'money' ? ' kr' : ''}
                  </span>)}
                {entry.currency && entry.currency !== 'money' && (<img src={getItemUrl(entry.currency)} alt={entry.currency} style={{ width: '2vh' }}/>)}
              </div>
            </div>
            <div className="inventory-slot-image" style={{ backgroundImage: image ? `url(${JSON.stringify(image)})` : undefined }}/>
            <div className="inventory-slot-footer">
              {inventoryType !== 'shop' && entry.durability !== undefined && <WeightBar percent={entry.durability} durability/>}
              <div className="inventory-slot-label">{entry.metadata?.label || Items[entry.name]?.label || entry.name}</div>
            </div>
          </>) : image ? (<div className="inventory-slot-image" style={{ backgroundImage: `url(${JSON.stringify(image)})` }}/>) : (item.slot <= 5 && inventoryType === 'player' && <div className="inventory-slot-number">{item.slot}</div>)}
      </div>
    </div>);
};
export default React.memo(React.forwardRef(InventorySlot));
