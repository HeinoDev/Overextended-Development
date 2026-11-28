import React, { useState } from 'react';
import { getItemUrl, isSlotWithItem } from '../../helpers';
import useNuiEvent from '../../hooks/useNuiEvent';
import { Items } from '../../store/items';
import WeightBar from '../utils/WeightBar';
import { useAppSelector } from '../../store';
import { selectLeftInventory } from '../../store/inventory';
import SlideUp from '../utils/transitions/SlideUp';
const InventoryHotbar: React.FC = () => {
    const [hotbarVisible, setHotbarVisible] = useState(false);
    const items = useAppSelector(selectLeftInventory).items.slice(0, 5);
    const [handle, setHandle] = useState<NodeJS.Timeout>();
    useNuiEvent('toggleHotbar', () => {
        if (hotbarVisible) {
            setHotbarVisible(false);
        }
        else {
            if (handle)
                clearTimeout(handle);
            setHotbarVisible(true);
            setHandle(setTimeout(() => setHotbarVisible(false), 3000));
        }
    });
    return (<SlideUp in={hotbarVisible}>
      <div className="hotbar-container">
        {items.map((item) => (<div className="hotbar-item-slot" key={`hotbar-${item.slot}`}>
            <div className="hotbar-card">
              <div className="hotbar-slot-number">{item.slot}</div>
              {isSlotWithItem(item) ? (<>
                  <div className="hotbar-item-info">
                    {item.count > 0 && <span className="hotbar-count">{item.count.toLocaleString('da-DK')}x</span>}
                  </div>
                  <div className="hotbar-image" style={{ backgroundImage: `url(${JSON.stringify(getItemUrl(item))})` }}/>
                  <div className="hotbar-footer">
                    {item.durability !== undefined && <WeightBar percent={item.durability} durability/>}
                    <div className="hotbar-label">{item.metadata?.label || Items[item.name]?.label || item.name}</div>
                  </div>
                </>) : <div className="hotbar-empty-slot"/>}
            </div>
          </div>))}
      </div>
    </SlideUp>);
};
export default InventoryHotbar;
