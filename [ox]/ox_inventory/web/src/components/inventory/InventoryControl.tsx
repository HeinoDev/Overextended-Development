import React, { useState } from 'react';
import { useDrop } from 'react-dnd';
import { useAppDispatch, useAppSelector } from '../../store';
import { selectItemAmount, setItemAmount } from '../../store/inventory';
import { DragSource } from '../../typings';
import { onUse } from '../../dnd/onUse';
import { onGive } from '../../dnd/onGive';
import { Locale } from '../../store/locale';
import UsefulControls from './UsefulControls';
const InventoryControl: React.FC = () => {
    const itemAmount = useAppSelector(selectItemAmount);
    const dispatch = useAppDispatch();
    const [infoVisible, setInfoVisible] = useState(false);
    const [{ active: useActive }, use] = useDrop<DragSource, void, {
        active: boolean;
    }>(() => ({
        canDrop: (source) => source.inventory === 'player',
        collect: (monitor) => ({ active: monitor.isOver() && monitor.canDrop() }),
        accept: 'SLOT',
        drop: (source) => {
            source.inventory === 'player' && onUse(source.item);
        },
    }));
    const [{ active: giveActive }, give] = useDrop<DragSource, void, {
        active: boolean;
    }>(() => ({
        canDrop: (source) => source.inventory === 'player',
        collect: (monitor) => ({ active: monitor.isOver() && monitor.canDrop() }),
        accept: 'SLOT',
        drop: (source) => {
            source.inventory === 'player' && onGive(source.item);
        },
    }));
    const inputHandler = (event: React.ChangeEvent<HTMLInputElement>) => {
        event.target.valueAsNumber =
            isNaN(event.target.valueAsNumber) || event.target.valueAsNumber < 0 ? 0 : Math.floor(event.target.valueAsNumber);
        dispatch(setItemAmount(event.target.valueAsNumber));
    };
    return (<>
      <UsefulControls infoVisible={infoVisible} setInfoVisible={setInfoVisible}/>
      <div className="inventory-control">
        <div className="inventory-control-wrapper">
          <div className="control-group inventory-quantity">
            <label htmlFor="inventory-quantity">{Locale.ui_quantity || 'Antal'}</label>
            <input id="inventory-quantity" className="inventory-control-input" type="number" placeholder="Alle" value={itemAmount || ''} onChange={inputHandler} min={0}/>
          </div>
          <div className="control-divider"/>
          <button className={`inventory-control-button btn-info${useActive ? ' active-drop' : ''}`} ref={use}>
            <svg aria-hidden="true" viewBox="0 0 640 640"><path fill="currentColor" d="M352 96c0-17.7-14.3-32-32-32s-32 14.3-32 32v208c0 8.8-7.2 16-16 16s-16-7.2-16-16V128c0-17.7-14.3-32-32-32s-32 14.3-32 32v272c0 1.5 0 3.1.1 4.6L131.6 347c-16-15.2-41.3-14.6-56.6 1.4s-14.6 41.3 1.4 56.6l112.4 107c43.1 41.1 100.4 64 160 64H368c97.2 0 176-78.8 176-176V192c0-17.7-14.3-32-32-32s-32 14.3-32 32v112c0 8.8-7.2 16-16 16s-16-7.2-16-16V128c0-17.7-14.3-32-32-32s-32 14.3-32 32v176c0 8.8-7.2 16-16 16s-16-7.2-16-16z"/></svg>
            <span>{Locale.ui_use || 'BRUG'}</span>
          </button>
          <button className={`inventory-control-button btn-info${giveActive ? ' active-drop' : ''}`} ref={give}>
            <svg aria-hidden="true" viewBox="0 0 640 512"><path fill="currentColor" d="m323.4 85.2l-96.8 78.4c-16.1 13-19.2 36.4-7 53.1c12.9 17.8 38 21.3 55.3 7.8l99.3-77.2c7-5.4 17-4.2 22.5 2.8s4.2 17-2.8 22.5L373 188.8l139 128V128h-.7l-3.9-2.5L434.8 79c-15.3-9.8-33.2-15-51.4-15c-21.8 0-43 7.5-60 21.2m22.8 124.4l-51.7 40.2c-31.5 24.6-77.2 18.2-100.8-14.2c-22.2-30.5-16.6-73.1 12.7-96.8l83.2-67.3c-11.6-4.9-24.1-7.4-36.8-7.4C234 64 215.7 69.6 200 80l-72 48v224h28.2l91.4 83.4c19.6 17.9 49.9 16.5 67.8-3.1c5.5-6.1 9.2-13.2 11.1-20.6l17 15.6c19.5 17.9 49.9 16.6 67.8-2.9c4.5-4.9 7.8-10.6 9.9-16.5c19.4 13 45.8 10.3 62.1-7.5c17.9-19.5 16.6-49.9-2.9-67.8zM16 128c-8.8 0-16 7.2-16 16v208c0 17.7 14.3 32 32 32h32c17.7 0 32-14.3 32-32V128zm32 192a16 16 0 1 1 0 32a16 16 0 1 1 0-32m496-192v224c0 17.7 14.3 32 32 32h32c17.7 0 32-14.3 32-32V144c0-8.8-7.2-16-16-16zm32 208a16 16 0 1 1 32 0a16 16 0 1 1-32 0"/></svg>
            <span>{Locale.ui_give || 'GIV'}</span>
          </button>
          <div className="control-divider"/>
          <button className={`inventory-control-button btn-info${infoVisible ? ' active' : ''}`} onClick={() => setInfoVisible(!infoVisible)} aria-label={Locale.ui_usefulcontrols || 'Genveje'} aria-expanded={infoVisible}>
            <svg aria-hidden="true" viewBox="0 0 192 512"><path fill="currentColor" d="M48 80a48 48 0 1 1 96 0a48 48 0 1 1-96 0M0 224c0-17.7 14.3-32 32-32h64c17.7 0 32 14.3 32 32v224h32c17.7 0 32 14.3 32 32s-14.3 32-32 32H32c-17.7 0-32-14.3-32-32s14.3-32 32-32h32V256H32c-17.7 0-32-14.3-32-32"/></svg>
          </button>
        </div>
      </div>
    </>);
};
export default InventoryControl;
