import React, { useEffect, useState } from 'react';
import { useAppDispatch, useAppSelector } from '../../store';
import { selectItemAmount, setItemAmount } from '../../store/inventory';
const clampInt = (n: number) => Math.max(0, Math.floor(Number.isFinite(n) ? n : 0));
type Props = {
    size?: number;
};
const MinimalCraftingControl: React.FC<Props> = ({ size = 50 }) => {
    const storeAmount = useAppSelector(selectItemAmount);
    const dispatch = useAppDispatch();
    const [val, setVal] = useState<number>(storeAmount ?? 0);
    useEffect(() => setVal(storeAmount ?? 0), [storeAmount]);
    const onChange = (e: React.ChangeEvent<HTMLInputElement>) => {
        const next = clampInt(e.target.valueAsNumber);
        setVal(next);
        dispatch(setItemAmount(next));
    };
    const inputW = Math.max(24, Math.floor(size * 0.7));
    const inputH = Math.max(18, Math.floor(size * 0.42));
    return (<div>
      <div className="relative rotate-45 rounded-md bg-[#1a1d21] border border-[#2a2d31] shadow-[inset_0_0_24px_6px_rgba(16,16,18,1)] transition focus-within:ring-2 focus-within:ring-emerald-500/70" style={{ width: size, height: size }}>
        <input aria-label="Antal" type="number" min={0} value={val} onChange={onChange} onFocus={(e) => e.currentTarget.select()} className="absolute left-1/2 top-1/2 -translate-x-1/2 -translate-y-1/2 -rotate-45 text-center text-xs bg-transparent outline-none border-none text-gray-100 [appearance:textfield]" style={{ width: inputW, height: inputH, lineHeight: `${inputH}px` }}/>
      </div>
    </div>);
};
export default MinimalCraftingControl;
