import React, { useEffect, useMemo, useRef, useState } from 'react';
import { Inventory } from '../../typings';
import WeightBar from '../utils/WeightBar';
import InventorySlot from './InventorySlot';
import { getTotalWeight } from '../../helpers';
import { useAppSelector } from '../../store';
import { useIntersection } from '../../hooks/useIntersection';
const PAGE_SIZE = 30;
const ROWS_WHEN_COMPACT = 3;
const InventoryGrid: React.FC<{
    inventory: Inventory;
    compact?: boolean;
}> = ({ inventory, compact }) => {
    const weight = useMemo(() => (inventory.maxWeight !== undefined ? Math.floor(getTotalWeight(inventory.items) * 1000) / 1000 : 0), [inventory.maxWeight, inventory.items]);
    const [page, setPage] = useState(0);
    const containerRef = useRef<HTMLDivElement | null>(null);
    const { ref, entry } = useIntersection({ threshold: 0.5 });
    const isBusy = useAppSelector((state) => state.inventory.isBusy);
    const percent = inventory.maxWeight ? (weight / inventory.maxWeight) * 100 : 0;
    const capacity = percent >= 100 ? 'full' : percent >= 95 ? 'critical' : percent >= 85 ? 'warning' : '';
    const capacityLabel = capacity === 'full' ? 'Fuld' : capacity === 'critical' ? 'Næsten fuld' : 'Snart fuld';
    useEffect(() => {
        if (entry && entry.isIntersecting) {
            setPage((prev) => ++prev);
        }
    }, [entry]);
    const placeholderMap = useMemo(() => {
        const m = new Map<number, any>();
        inventory.placeholderItems?.forEach((p) => m.set(p.slot, p));
        return m;
    }, [inventory.placeholderItems]);
    const displayed = useMemo(() => {
        return inventory.items.map((it) => {
            const hasRealItem = !!it?.name;
            const ph = !hasRealItem ? placeholderMap.get(it.slot) : undefined;
            return {
                item: ph ?? it,
                isPlaceholder: !hasRealItem && !!ph,
            };
        });
    }, [inventory.items, placeholderMap]);
    const containerStyle: React.CSSProperties | undefined = compact ? { height: `calc(var(--inv-row-size) * ${ROWS_WHEN_COMPACT} + var(--inv-row-gap) * ${ROWS_WHEN_COMPACT - 1})` } : undefined;
    return (<>
      <div className="inventory-grid-wrapper" style={{ pointerEvents: isBusy ? 'none' : 'auto' }}>
        <div className={`inventory-header${capacity ? ` weight-${capacity}` : ''}`}>
          <div className="inventory-header-top">
            <h2 className="inventory-label">
              {inventory.label} {inventory.type === 'player' && `| ID: ${inventory.id}`}
            </h2>
            {!!inventory.maxWeight && (<div className="inventory-weight-text">
                {capacity && <span className="weight-status">{capacityLabel}</span>}
                <span>
                  <span className="weight-current">{(weight / 1000).toLocaleString('da-DK')}</span>
                  {' / '}{(inventory.maxWeight / 1000).toLocaleString('da-DK')} kg
                </span>
              </div>)}
          </div>
          <WeightBar percent={percent}/>
        </div>
        <div className="inventory-grid-container" ref={containerRef} style={containerStyle}>
          <>
            {displayed.slice(0, (page + 1) * PAGE_SIZE).map(({ item, isPlaceholder }, index) => (<InventorySlot key={`${inventory.type}-${inventory.id}-${item.slot}`} item={item} isPlaceholder={isPlaceholder} ref={index === (page + 1) * PAGE_SIZE - 1 ? ref : null} inventoryType={inventory.type} inventoryGroups={inventory.groups} inventoryId={inventory.id}/>))}
          </>
        </div>
      </div>
    </>);
};
export default InventoryGrid;
