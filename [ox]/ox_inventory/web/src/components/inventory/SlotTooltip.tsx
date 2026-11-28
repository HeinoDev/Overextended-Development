import { Inventory, SlotWithItem } from '../../typings';
import React, { Fragment, useMemo } from 'react';
import { Items } from '../../store/items';
import { Locale } from '../../store/locale';
import ReactMarkdown from 'react-markdown';
import { useAppSelector } from '../../store';
import Divider from '../utils/Divider';
const SlotTooltip: React.ForwardRefRenderFunction<HTMLDivElement, {
    item: SlotWithItem;
    inventoryType: Inventory['type'];
    style: React.CSSProperties;
}> = ({ item, inventoryType, style }, ref) => {
    const additionalMetadata = useAppSelector((state) => state.inventory.additionalMetadata);
    const itemData = useMemo(() => Items[item.name], [item]);
    const description = item.metadata?.description || itemData?.description;
    const ammoName = itemData?.ammoName && Items[itemData?.ammoName]?.label;
    return (<>
      {!itemData ? (<div className="tooltip-wrapper" ref={ref} style={style}>
          <div className="tooltip-header-wrapper">
            <p>{item.name}</p>
          </div>
          <Divider />
        </div>) : (<div style={{ ...style }} className="tooltip-wrapper" ref={ref}>
          <div className="tooltip-header-wrapper">
            <p>{item.metadata?.label || itemData.label || item.name}</p>
            <p>{item.metadata?.type}</p>
          </div>
          <Divider />
          {description && (<div className="tooltip-description">
              <ReactMarkdown className="tooltip-markdown">{description}</ReactMarkdown>
            </div>)}

          {item.durability !== undefined && (<p>
              {Locale.ui_durability}: {Math.trunc(item.durability)}
            </p>)}

          {item.metadata?.ammo !== undefined && (<p>
              {Locale.ui_ammo}: {item.metadata.ammo}
            </p>)}

          {ammoName && (<p>
              {Locale.ammo_type}: {ammoName}
            </p>)}

          {item.metadata?.serial && (<p>
              {Locale.ui_serial}: {item.metadata.serial}
            </p>)}

          {item.metadata?.components && item.metadata?.components[0] && (<p>
              {Locale.ui_components}:{' '}
              {(item.metadata?.components).map((component: string, index: number, array: [
                ]) => index + 1 === array.length ? Items[component]?.label : Items[component]?.label + ', ')}
            </p>)}

          {item.metadata?.weapontint && (<p>
              {Locale.ui_tint}: {item.metadata.weapontint}
            </p>)}
          
          {additionalMetadata.map((data: {
                metadata: string;
                value: string;
            }, index: number) => (<Fragment key={`metadata-${index}`}>
              {item.metadata && item.metadata[data.metadata] && (<p>
                  {data.value}: {item.metadata[data.metadata]}
                </p>)}
            </Fragment>))}
        </div>)}
    </>);
};
export default React.forwardRef(SlotTooltip);
