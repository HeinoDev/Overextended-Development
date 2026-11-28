import React, { useEffect, useMemo, useState } from 'react';
import type { Recipe } from '../../typings/recipe';
import { useAppDispatch, useAppSelector } from '../../store';
import { selectRightInventory } from '../../store/inventory';
import { selectRecipesAsArray, selectRecipesMap } from '../../store/recipes';
import { fetchNui } from '../../utils/fetchNui';
import { getItemUrl } from '../../helpers';
import { markDone, selectQueue, startNext } from '../../store/queue';
import type { CraftingJob } from '../../typings/queue';
const isObject = (v: any) => v !== null && typeof v === 'object' && !Array.isArray(v);
const isEmptyMeta = (m: any) => m == null || (isObject(m) && Object.keys(m).length === 0);
const metaContains = (have: any, req: any): boolean => {
    if (req == null)
        return true;
    if (!isObject(req) && !Array.isArray(req))
        return have === req;
    if (Array.isArray(req)) {
        if (Array.isArray(have))
            return req.every((val) => have.some((h) => metaContains(h, val)));
        return req.some((val) => metaContains(have, val));
    }
    if (!isObject(have))
        return false;
    for (const k of Object.keys(req)) {
        if (!(k in have))
            return false;
        if (!metaContains(have[k], req[k]))
            return false;
    }
    return true;
};
const haveCount = (inv: any, itemName: string, requiredMeta?: Record<string, any>) => {
    if (!inv?.items)
        return 0;
    const useMeta = !isEmptyMeta(requiredMeta);
    return inv.items.reduce((acc: number, it: any) => {
        if (it?.name !== itemName)
            return acc;
        if (useMeta && !metaContains(it?.metadata, requiredMeta))
            return acc;
        const c = Number(it?.count ?? it?.amount ?? 0);
        return acc + (Number.isFinite(c) ? c : 0);
    }, 0);
};
const isUnlockIng = (ing: any) => ing?.isUnlocking === true;
const isHiddenIng = (ing: any) => ing?.hidden === true;
const unlockSatisfied = (r: Recipe, inv: any): boolean => {
    const unlocks = r.ingredients?.filter(isUnlockIng) ?? [];
    if (!unlocks.length)
        return false;
    return unlocks.every((ing) => haveCount(inv, ing.name, ing.metadata) >= Math.max(1, Number(ing.count ?? 1)));
};
const isLearnedEffective = (r: Recipe, inv: any) => {
    const hasUnlocks = !!(r.ingredients && r.ingredients.some(isUnlockIng));
    if (hasUnlocks)
        return unlockSatisfied(r, inv);
    if (typeof r.learned === 'boolean')
        return r.learned;
    return true;
};
const CASH_ITEMS = ['cash', 'money', 'dollars'];
const haveCash = (inv: any) => CASH_ITEMS.reduce((sum, name) => sum + haveCount(inv, name), 0);
const clamp = (n: number, min: number, max: number) => Math.max(min, Math.min(max, n));
const displayLabel = (r: Recipe) => r.label;
const nowSec = () => Math.floor(Date.now() / 1000);
const statusLabels: Record<string, string> = {
    queued: 'I kø',
    in_progress: 'Under behandling',
    done: 'Færdig',
    cancelled: 'Annulleret',
};
const CraftingInventory: React.ForwardRefRenderFunction<HTMLDivElement> = () => {
    const dispatch = useAppDispatch();
    const rightInventory = useAppSelector(selectRightInventory);
    const recipes = useAppSelector(selectRecipesAsArray);
    const recipesMap = useAppSelector(selectRecipesMap);
    const queue = useAppSelector(selectQueue);
    const [search, setSearch] = useState('');
    const [selected, setSelected] = useState<Recipe | null>(recipes[0] ?? null);
    const [qty, setQty] = useState(1);
    const [now, setNow] = useState(nowSec());
    useEffect(() => {
        const id = setInterval(() => setNow(nowSec()), 1000);
        return () => clearInterval(id);
    }, []);
    const filtered = useMemo(() => {
        const q = search.trim().toLowerCase();
        return recipes
            .filter((r) => isLearnedEffective(r, rightInventory))
            .filter((r) => displayLabel(r).toLowerCase().includes(q));
    }, [recipes, rightInventory, search]);
    useEffect(() => {
        const isStillVisible = selected ? filtered.some((r) => r.id === selected.id) : false;
        const next = isStillVisible ? selected : (filtered[0] ?? null);
        const currId = selected?.id ?? null;
        const nextId = next?.id ?? null;
        if (currId !== nextId)
            setSelected(next);
    }, [filtered, selected]);
    const cashOnHand = useMemo(() => haveCash(rightInventory), [rightInventory]);
    const unitCost = selected?.cashCost ?? 0;
    const totalCost = unitCost * qty;
    const hasEnoughCash = unitCost <= 0 || cashOnHand >= totalCost;
    const canCraft = useMemo(() => {
        if (!selected)
            return false;
        if (!isLearnedEffective(selected, rightInventory))
            return false;
        const hasUnlocks = selected.ingredients.filter(isUnlockIng);
        const unlockOK = hasUnlocks.every((ing) => haveCount(rightInventory, ing.name, ing.metadata) >= Math.max(1, Number(ing.count ?? 1)));
        if (!unlockOK)
            return false;
        const hasMaterials = selected.ingredients
            .filter((ing) => !isUnlockIng(ing))
            .every((ing) => {
            const have = haveCount(rightInventory, ing.name, ing.metadata);
            const need = Math.max(0, Number(ing.count ?? 0)) * qty;
            return have >= need;
        });
        return hasMaterials && (unitCost ? cashOnHand >= totalCost : true);
    }, [selected, rightInventory, qty, cashOnHand, totalCost]);
    const maxCraftable = useMemo(() => {
        if (!selected || !isLearnedEffective(selected, rightInventory))
            return 0;
        let max = Infinity;
        for (const ing of selected.ingredients.filter((x) => !isUnlockIng(x))) {
            const have = haveCount(rightInventory, ing.name, ing.metadata);
            const needPerUnit = Math.max(1, Number(ing.count ?? 0));
            max = Math.min(max, Math.floor(have / needPerUnit));
        }
        if (unitCost > 0) {
            const byCash = Math.floor(cashOnHand / unitCost);
            max = Math.min(max, byCash);
        }
        return !isFinite(max) ? 0 : Math.max(0, max);
    }, [selected, rightInventory, cashOnHand, unitCost]);
    useEffect(() => {
        const running = queue.some((j) => j.status === 'in_progress');
        const hasQueued = queue.some((j) => j.status === 'queued');
        if (!running && hasQueued)
            dispatch(startNext());
    }, [dispatch, queue]);
    useEffect(() => {
        for (const j of queue) {
            if (j.status === 'in_progress' && j.startedAt) {
                const endAt = j.startedAt + j.durationSec;
                if (now >= endAt)
                    dispatch(markDone({ id: j.id, finishedAt: endAt }));
            }
        }
    }, [dispatch, now, queue]);
    const addToQueue = async () => {
        if (!selected)
            return;
        await fetchNui('crafting:addToQueue', { recipeId: selected.id, quantity: qty });
    };
    const onReceive = async (job: CraftingJob) => {
        await fetchNui('crafting:receive', { jobId: job.id });
    };
    const removeFromQueue = async (job: CraftingJob) => {
        await fetchNui('crafting:removeFromQueue', { jobId: job.id });
    };
    type Decorated = CraftingJob & {
        predictedStartAt?: number;
        predictedEndAt?: number;
        timeLeftSec: number;
        position: number;
    };
    const nowSecVal = now;
    const decoratedQueue: Decorated[] = useMemo(() => {
        let cursor = nowSecVal;
        const out: Decorated[] = [];
        let seenRunning = false;
        for (let i = 0; i < queue.length; i++) {
            const j = queue[i];
            let timeLeftSec = 0;
            let predictedStartAt: number | undefined;
            let predictedEndAt: number | undefined;
            if (j.status === 'in_progress' && j.startedAt) {
                const endAt = j.startedAt + j.durationSec;
                timeLeftSec = Math.max(0, endAt - nowSecVal);
                cursor = Math.max(cursor, endAt);
                seenRunning = true;
                predictedStartAt = j.startedAt;
                predictedEndAt = endAt;
            }
            else if (j.status === 'queued') {
                predictedStartAt = seenRunning || out.some((x) => x.status !== 'done' && x.status !== 'received') ? cursor : nowSecVal;
                predictedEndAt = predictedStartAt + j.durationSec;
                timeLeftSec = Math.max(0, predictedEndAt - nowSecVal);
                cursor = predictedEndAt;
            }
            else if (j.status === 'done') {
                timeLeftSec = 0;
                if (j.startedAt) {
                    predictedStartAt = j.startedAt;
                    predictedEndAt = j.finishedAt ?? (j.startedAt + j.durationSec);
                }
            }
            else if (j.status === 'received') {
                timeLeftSec = 0;
            }
            out.push({ ...j, predictedStartAt, predictedEndAt, timeLeftSec, position: i + 1 });
        }
        return out;
    }, [queue, nowSecVal]);
    return (<div className="select-none w-[720px] mt-[30px] rounded-xl border border-[#2a2d31] bg-[#0f1115]/85 p-4 shadow-[inset_0_0_40px_10px_rgba(16,16,18,1)] flex flex-col overflow-hidden" style={{ height: 'var(--stacked-height, 72vh)' }}>
      <div className="mb-3 flex items-center justify-between shrink-0">
        <p className="uppercase tracking-[0.22em] text-[11px] text-[#adadad]">Opskrifter</p>
        <div className="flex items-center gap-2">
          <div className="relative">
            <input className="inventory-control-input h-9 w-60 rounded-md border border-[#2a2d31] bg-[#1a1d21] pl-9 pr-3 text-sm placeholder-gray-500 focus:outline-none" placeholder="Søg..." value={search} onChange={(e) => setSearch(e.target.value)}/>
            <svg className="pointer-events-none absolute left-2 top-2.5 h-5 w-5 text-gray-400" viewBox="0 0 24 24" fill="none">
              <path d="M21 21l-4.35-4.35M17 10.5A6.5 6.5 0 1 1 4 10.5a6.5 6.5 0 0 1 13 0Z" stroke="currentColor" strokeWidth="1.5"/>
            </svg>
          </div>
          <button className="grid h-9 w-9 place-items-center rounded-md border border-[#2a2d31] bg-[#1a1d21] text-[#adadad] hover:bg-[rgba(12,12,12,0.8)]" title="Filter">
            <svg viewBox="0 0 24 24" className="h-5 w-5" fill="none">
              <path d="M4 6h16M7 12h10M10 18h4" stroke="currentColor" strokeWidth="1.6" strokeLinecap="round"/>
            </svg>
          </button>
        </div>
      </div>

      <div className="min-h-0 flex-1 overflow-y-auto pr-1 space-y-4">
        <div>
          <div className="grid grid-cols-5 gap-[6px] content-start min-w-0 max-h-[270px] overflow-y-auto">
            {filtered.map((r) => {
            const isSelected = selected?.id === r.id;
            return (<button key={r.id} onClick={() => setSelected(r)} className={[
                    'inventory-slot relative overflow-hidden transition',
                    'w-full aspect-square',
                    isSelected ? 'ring-2 ring-[#01b888]' : '',
                ].join(' ')} style={{ backgroundImage: `url('${getItemUrl(r.id)}')` }} title={displayLabel(r)}>
                  <span className="absolute left-1 top-1 inline-flex h-5 items-center rounded-md border border-[#3d6d3d] bg-[#1a2717]/90 px-1.5 text-[11px] leading-none text-[#e5f3df] shadow-[inset_0_0_0_1px_rgba(61,109,61,.25),0_0_6px_rgba(61,109,61,.25)]">
                    {r.badgeCount ?? 0}
                  </span>

                  <div className="inventory-slot-label-box relative w-full h-full">
                    <p className="inventory-slot-label-text absolute inset-x-0 bottom-2">{displayLabel(r)}</p>
                  </div>
                </button>);
        })}
          </div>

          {!filtered.length && (<div className="py-6 text-center text-sm text-[#adadad]">Ingen opskrifter fundet</div>)}
        </div>

        <div className="h-px w-full bg-white/10"/>

        <div className="flex flex-col">
          <p className="text-[20px] leading-6 tracking-wide text-white">
            {selected ? displayLabel(selected) : 'Vælg en opskrift'}
          </p>

          {selected && (<>
              <div className="mt-2 flex items-center gap-2">
                <span className="text-[11px] uppercase tracking-[0.22em] text-[#adadad]">Crafting Tid:</span>
                <span className="inline-flex h-5 items-center rounded-md border border-[#3d6d3d] bg-[#1a2717]/90 px-1.5 text-[12px] leading-none text-[#e5f3df] shadow-[inset_0_0_0_1px_rgba(61,109,61,.25),0_0_6px_rgba(61,109,61,.25)]">
                  {(selected.time ?? 0) * qty}s
                </span>
              </div>

              {unitCost > 0 && (<div className="mt-2 flex items-center gap-2">
                  <span className="text-[11px] uppercase tracking-[0.22em] text-[#adadad]">Kontanter påkrævet:</span>
                  <span className={['text-[13px] font-medium', hasEnoughCash ? 'text-[#01b888]' : 'text-[#e05555]'].join(' ')}>
                    {totalCost},- DKK
                  </span>
                </div>)}
            </>)}

          <div className="mt-4 w-full">
            <p className="text-[11px] uppercase tracking-[0.22em] text-[#adadad]">Items påkrævet</p>
            <div className="mt-2 grid grid-cols-8 gap-[6px] content-start min-w-0">
              {selected?.ingredients.map((ing) => {
            const unlock = isUnlockIng(ing);
            const hidden = isHiddenIng(ing);
            const have = haveCount(rightInventory, ing.name, ing.metadata);
            const need = unlock ? Math.max(1, Number(ing.count ?? 1)) : (Math.max(0, Number(ing.count ?? 0)) * qty);
            const ok = have >= need;
            const obscure = hidden || (unlock && !ok);
            return (<div key={ing.name + JSON.stringify(ing.metadata ?? {}) + String(unlock)} className="inventory-slot group relative w-full aspect-square overflow-visible">
                    <div className="absolute inset-0 bg-cover bg-center overflow-hidden rounded" style={{ backgroundImage: obscure ? 'none' : `url('${getItemUrl(ing.name)}')` }}/>
                    
                    {unlock && (<span className="absolute left-1 top-1 rounded px-1 text-[10px] leading-4 border border-[#3d6d3d] bg-[#1a2717]/90 text-[#e5f3df]">
                        Unlock
                      </span>)}

                    {obscure ? (<div className="absolute inset-0 grid place-items-center">
                        <svg viewBox="0 0 24 24" className="h-8 w-8 text-[#adadad] opacity-70" aria-hidden="true">
                          <path d="M12 17a1 1 0 1 0 0 2 1 1 0 0 0 0-2Zm.02-12C9.8 5 8 6.73 8 9a1 1 0 1 0 2 0c0-1.16.86-2 2.02-2 1.08 0 1.98.8 1.98 1.86 0 .84-.45 1.27-1.31 1.78-.88.52-1.69 1.22-1.69 2.36V14a1 1 0 1 0 2 0v-.01c0-.48.2-.7 1.02-1.18.98-.58 1.98-1.41 1.98-3.0C16 6.67 14.32 5 12.02 5Z" fill="currentColor"/>
                        </svg>
                      </div>) : (<>
                        <div className="
                            pointer-events-none absolute left-1/2 -top-2 -translate-x-1/2 -translate-y-full
                            whitespace-nowrap rounded-md border border-[#2a2d31] bg-[#0f1115] px-2 py-1
                            text-[11px] text-white shadow-[0_6px_20px_rgba(0,0,0,0.45)]
                            opacity-0 transition-opacity duration-150 group-hover:opacity-100
                          ">
                          {ing.label ?? ing.name}
                          <div className="absolute left-1/2 top-full h-2 w-2 -translate-x-1/2" style={{
                        clipPath: 'polygon(50% 0%, 0% 100%, 100% 100%)',
                        background: '#0f1115',
                        borderLeft: '1px solid #2a2d31',
                        borderRight: '1px solid #2a2d31',
                        borderBottom: '1px solid #2a2d31',
                        transform: 'translate(-50%, 0) rotate(180deg)',
                    }}/>
                        </div>
                      </>)}

                    <span className={[
                    'absolute right-1 bottom-1 inline-flex h-5 items-center rounded-md border px-1.5 text-[11px] leading-none',
                    ok
                        ? 'border-[#3d6d3d] bg-[#1a2717]/90 text-[#e5f3df] shadow-[inset_0_0_0_1px_rgba(61,109,61,.25),0_0_6px_rgba(61,109,61,.25)]'
                        : 'border-[#5f1111] bg[rgba(124,19,19,0.45)] text-white/90 shadow-none',
                ].join(' ')}>
                      {have}/{need}
                    </span>
                  </div>);
        })}
              {!selected?.ingredients?.length && (<div className="col-span-full py-2 text-center text-sm text-[#adadad]">
                  Ingen ingredienser fundet
                </div>)}
            </div>
          </div>

          <p className="mt-6 mb-2 text-[11px] uppercase tracking-[0.22em] text-[#adadad]">Antal</p>

          <div className="w-full flex items-center justify-between">
            <div className="flex">
              <button onClick={() => setQty((v) => clamp(v - 1, 1, 999))} className="h-10 w-10 rounded-l[6px] border border-r-0 border-[#2a2d31] bg-[#1a1d21] text-white hover:bg-[rgba(12,12,12,0.8)]">–</button>
              <input type="number" value={qty} onChange={(e) => setQty(clamp(Number(e.target.value) || 1, 1, 999))} onFocus={(e) => e.currentTarget.select()} className="inventory-control-input h-10 w-14 rounded-none border border-[#2a2d31] bg-[#111316] text-center text-white"/>
              <button onClick={() => setQty((v) => clamp(v + 1, 1, 999))} className="h-10 w-10 rounded-r[6px] border border-l-0 border-[#2a2d31] bg-[#1a1d21] text-white hover:bg-[rgba(12,12,12,0.8)]">+</button>
            </div>

            <button onClick={addToQueue} disabled={!selected || !canCraft || maxCraftable <= 0} className={[
            'inventory-control-button h-10 w-[330px] rounded-[6px] border text-sm uppercase tracking-[0.22em]',
            !selected || !canCraft || maxCraftable <= 0 ? 'cursor-not-allowed opacity-50' : 'border-[#045e4349] shadow-[inset_0_0_20px_2px_rgba(6,43,36,0.336)]',
        ].join(' ')} style={{ backgroundColor: '#1a1d21', color: '#fff' }}>
              Tilføj til køen
            </button>
          </div>
        </div>

        <div>
          <div className="mb-3 h-px w-full bg-white/10"/>
          <div className="flex items-center justify-between">
            <p className="text-[11px] uppercase tracking-[0.22em] text-[#adadad]">Kø</p>
          </div>

          {decoratedQueue.length === 0 ? (<p className="mt-2 text-sm text-[#adadad]">Køen er tom</p>) : (<div className="mt-2 overflow-y-auto pr-1 space-y-2">
              {decoratedQueue.map((j) => {
                const recipe = recipesMap[j.recipeId];
                const img = getItemUrl(j.recipeId);
                const timeLeftText = j.status === 'in_progress'
                    ? `${j.timeLeftSec}s`
                    : j.status === 'queued'
                        ? `${Math.max(0, (j.predictedEndAt ?? 0) - now)}s`
                        : '0s';
                const canRemoveThis = (j.status === 'queued') && j.isOwner === true;
                return (<div key={j.id} className="flex items-center justify-between rounded-md border border-[#2a2d31] bg-[#0f1115] p-2">
                    <div className="flex items-center gap-2 min-w-0">
                      <div className="inventory-slot h-10 w-10 shrink-0 rounded bg-cover bg-center" style={{ backgroundImage: `url('${img}')` }} title={recipe ? displayLabel(recipe) : j.recipeLabel}/>
                      <div className="min-w-0">
                        <p className="truncate text-sm text-white">
                          #{j.position}{' '}
                          <span className="opacity-80">{j.recipeLabel}</span>
                          <span className="opacity-60"> × {j.qty}</span>
                        </p>
                      </div>
                    </div>

                    <div className="flex items-center gap-3">
                      <div className="text-right">
                        <p className="text-xs uppercase tracking-[0.12em] text-[#adadad]">Status</p>
                        <p className="text-sm text-white">
                          {statusLabels[j.status]}
                        </p>
                        <p className="text-center text-sm text-[#01b888]">
                          {timeLeftText}
                        </p>
                      </div>

                      {(j.status === 'in_progress' || j.status === 'queued') && (<div className="hidden md:block w-28">
                          <div className="h-2 w-full rounded bg-white/10 overflow-hidden">
                            <div className="h-2 bg-[#01b888]" style={{
                            width: j.status === 'in_progress' && j.startedAt
                                ? `${Math.min(100, (100 * (now - j.startedAt)) / j.durationSec)}%`
                                : j.status === 'queued'
                                    ? '0%'
                                    : '100%',
                        }}/>
                          </div>
                        </div>)}

                      <button onClick={() => removeFromQueue(j)} disabled={!canRemoveThis} className={[
                        'grid h-8 w-8 place-items-center rounded border',
                        canRemoveThis
                            ? 'border-[#2a2d31] text-[#adadad] hover:bg-[rgba(12,12,12,0.8)]'
                            : 'opacity-40 cursor-not-allowed border-[#2a2d31] text-[#616161]',
                    ].join(' ')} title={canRemoveThis ? 'Fjern fra kø' : j.isOwner ? 'Kan kun fjerne når i kø' : 'Kun ejer kan fjerne'}>
                        <svg viewBox="0 0 24 24" className="h-4 w-4" fill="none" aria-hidden="true">
                          <path d="M3 6h18M9 6v-.5A1.5 1.5 0 0 1 10.5 4h3A1.5 1.5 0 0 1 15 5.5V6m-7 0v12a2 2 0 0 0 2 2h4a2 2 0 0 0 2-2V6" stroke="currentColor" strokeWidth="1.4" strokeLinecap="round" strokeLinejoin="round"/>
                          <path d="M10 10v6M14 10v6" stroke="currentColor" strokeWidth="1.4" strokeLinecap="round"/>
                        </svg>
                      </button>

                      <button disabled={j.status !== 'done'} onClick={() => onReceive(j)} className={[
                        'h-8 px-3 rounded text-[12px] uppercase tracking-[0.14em] border',
                        j.status === 'done'
                            ? 'border-[#045e4349] text-white hover:bg-[rgba(12,12,12,0.8)]'
                            : 'opacity-40 cursor-not-allowed border-[#2a2d31] text-[#adadad]',
                    ].join(' ')}>
                        Modtag
                      </button>
                    </div>
                  </div>);
            })}
            </div>)}
        </div>
      </div>
    </div>);
};
export default React.memo(React.forwardRef(CraftingInventory));
