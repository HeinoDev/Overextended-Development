import { onUse } from '../../dnd/onUse';
import { onGive } from '../../dnd/onGive';
import { onDrop } from '../../dnd/onDrop';
import { Items } from '../../store/items';
import { fetchNui } from '../../utils/fetchNui';
import { Locale } from '../../store/locale';
import { isSlotWithItem } from '../../helpers';
import { setClipboard } from '../../utils/setClipboard';
import { useAppSelector } from '../../store';
import React from 'react';
import { Menu, MenuItem } from '../utils/menu/Menu';
import { getLeftSlotVis } from '../../store/buttonVisibility';
interface DataProps {
    action: string;
    component?: string;
    slot?: number;
    serial?: string;
    id?: number;
}
interface Button {
    label: string;
    index: number;
    group?: string;
    show?: boolean;
}
interface Group {
    groupName: string | null;
    buttons: ButtonWithIndex[];
}
interface ButtonWithIndex extends Button {
    index: number;
}
interface GroupedButtons extends Array<Group> {
}
const InventoryContext: React.FC = () => {
    const contextMenu = useAppSelector((state) => state.contextMenu);
    const item = contextMenu.item;
    const handleClick = (data: DataProps) => {
        if (!item)
            return;
        switch (data && data.action) {
            case 'use':
                onUse({ name: item.name, slot: item.slot });
                break;
            case 'give':
                onGive({ name: item.name, slot: item.slot });
                break;
            case 'drop':
                isSlotWithItem(item) && onDrop({ item: item, inventory: 'player' });
                break;
            case 'remove':
                fetchNui('removeComponent', { component: data?.component, slot: data?.slot });
                break;
            case 'removeAmmo':
                fetchNui('removeAmmo', item.slot);
                break;
            case 'copy':
                setClipboard(data.serial || '');
                break;
            case 'custom':
                fetchNui('useButton', { id: (data?.id || 0) + 1, slot: item.slot });
                break;
        }
    };
    const groupButtons = (buttons: any): GroupedButtons => {
        const vis = item ? getLeftSlotVis(item.slot) : null;
        const filtered = (buttons || []).map((b: Button, idx: number) => ({ ...b, index: idx })).filter((btn: ButtonWithIndex) => {
            if (btn.show === false)
                return false;
            if (vis && Object.prototype.hasOwnProperty.call(vis, btn.index)) {
                return !!(vis as any)[btn.index];
            }
            return true;
        });
        return filtered.reduce((groups: Group[], button: ButtonWithIndex) => {
            if (button.group) {
                const gi = groups.findIndex((g) => g.groupName === button.group);
                if (gi !== -1)
                    groups[gi].buttons.push(button);
                else
                    groups.push({ groupName: button.group, buttons: [button] });
            }
            else {
                groups.push({ groupName: null, buttons: [button] });
            }
            return groups;
        }, []);
    };
    return (<>
      <Menu>
        <MenuItem onClick={() => handleClick({ action: 'use' })} label={Locale.ui_use || 'Brug'}/>
        <MenuItem onClick={() => handleClick({ action: 'give' })} label={Locale.ui_give || 'Giv'}/>
        <MenuItem onClick={() => handleClick({ action: 'drop' })} label={Locale.ui_drop || 'Smid'}/>
        {item && item.metadata?.ammo > 0 && (<MenuItem onClick={() => handleClick({ action: 'removeAmmo' })} label={Locale.ui_remove_ammo}/>)}
        {item && item.metadata?.serial && (<MenuItem onClick={() => handleClick({ action: 'copy', serial: item.metadata?.serial })} label={Locale.ui_copy}/>)}
        {item && item.metadata?.components && item.metadata?.components.length > 0 && (<Menu label={Locale.ui_removeattachments}>
            {item &&
                item.metadata?.components.map((component: string, index: number) => (<MenuItem key={index} onClick={() => handleClick({ action: 'remove', component, slot: item.slot })} label={Items[component]?.label || ''}/>))}
          </Menu>)}
        {((item && item.name && Items[item.name]?.buttons?.length) || 0) > 0 && (<>
            {item &&
                item.name &&
                groupButtons(Items[item.name]?.buttons).map((group: Group, index: number) => (<React.Fragment key={index}>
                  {group.groupName ? (<Menu label={group.groupName}>
                      {group.buttons.map((button: Button) => (<MenuItem key={button.index} onClick={() => handleClick({ action: 'custom', id: button.index })} label={button.label}/>))}
                    </Menu>) : (group.buttons.map((button: Button) => (<MenuItem key={button.index} onClick={() => handleClick({ action: 'custom', id: button.index })} label={button.label}/>)))}
                </React.Fragment>))}
          </>)}
      </Menu>
    </>);
};
export default InventoryContext;
