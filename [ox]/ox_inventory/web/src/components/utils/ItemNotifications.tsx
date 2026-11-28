import React, { useContext, useRef } from 'react';
import { createPortal } from 'react-dom';
import { TransitionGroup } from 'react-transition-group';
import useNuiEvent from '../../hooks/useNuiEvent';
import useQueue from '../../hooks/useQueue';
import { Locale } from '../../store/locale';
import { getItemUrl } from '../../helpers';
import { SlotWithItem } from '../../typings';
import { Items } from '../../store/items';
import Fade from './transitions/Fade';
interface ItemNotificationProps {
    item: SlotWithItem;
    text: string;
}
export const ItemNotificationsContext = React.createContext<{
    add: (item: ItemNotificationProps) => void;
} | null>(null);
export const useItemNotifications = () => {
    const itemNotificationsContext = useContext(ItemNotificationsContext);
    if (!itemNotificationsContext)
        throw new Error(`ItemNotificationsContext undefined`);
    return itemNotificationsContext;
};
const ItemNotification = React.forwardRef((props: {
    item: ItemNotificationProps;
    style?: React.CSSProperties;
}, ref: React.ForwardedRef<HTMLDivElement>) => {
    const slotItem = props.item.item;
    const image = getItemUrl(slotItem);
    return (<div className="item-notification-card" style={props.style} ref={ref}>
        <div className="item-notification-image" style={{ backgroundImage: image ? `url(${JSON.stringify(image)})` : undefined }}/>
        <div className="item-notification-label">{slotItem.metadata?.label || Items[slotItem.name]?.label || slotItem.name}</div>
        <div className="item-notification-action">{props.item.text}</div>
      </div>);
});
export const ItemNotificationsProvider = ({ children }: {
    children: React.ReactNode;
}) => {
    const queue = useQueue<{
        id: number;
        item: ItemNotificationProps;
        ref: React.RefObject<HTMLDivElement>;
    }>();
    const nextId = useRef(0);
    const add = (item: ItemNotificationProps) => {
        const ref = React.createRef<HTMLDivElement>();
        const notification = { id: nextId.current++, item, ref };
        queue.add(notification);
        const timeout = setTimeout(() => {
            queue.remove();
            clearTimeout(timeout);
        }, 2500);
    };
    useNuiEvent<[
        item: SlotWithItem,
        text: string,
        count?: number
    ]>('itemNotify', ([item, text, count]) => {
        const label = Locale[text] || text;
        add({ item, text: count ? `${label} ${count}x` : label });
    });
    return (<ItemNotificationsContext.Provider value={{ add }}>
      {children}
      {createPortal(<TransitionGroup className="item-notification-container" role="log" aria-live="polite">
          {queue.values.map((notification) => (<Fade key={notification.id}>
              <ItemNotification item={notification.item} ref={notification.ref}/>
            </Fade>))}
        </TransitionGroup>, document.body)}
    </ItemNotificationsContext.Provider>);
};
