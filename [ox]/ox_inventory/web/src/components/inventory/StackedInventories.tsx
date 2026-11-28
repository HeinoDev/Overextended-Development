import React, { useEffect, useRef } from 'react';
import { useAppSelector } from '../../store';
import { selectLeftInventory, selectRightInventory } from '../../store/inventory';
import InventoryGrid from './InventoryGrid';
const StackedInventories: React.FC = () => {
    const leftInventory = useAppSelector(selectLeftInventory);
    const rightInventory = useAppSelector(selectRightInventory);
    const rootRef = useRef<HTMLDivElement>(null);
    useEffect(() => {
        const el = rootRef.current;
        if (!el)
            return;
        const host = el.parentElement;
        if (!host)
            return;
        const setVar = () => {
            const h = Math.ceil(el.getBoundingClientRect().height);
            host.style.setProperty('--stacked-height', `${h - 30}px`);
        };
        setVar();
        const ro = new ResizeObserver(setVar);
        ro.observe(el);
        return () => {
            ro.disconnect();
            host.style.removeProperty('--stacked-height');
        };
    }, []);
    return (<div ref={rootRef} className="flex flex-col gap-[20px]">
      <InventoryGrid inventory={leftInventory} compact/>
      {rightInventory && <InventoryGrid inventory={rightInventory} compact/>}
    </div>);
};
export default StackedInventories;
