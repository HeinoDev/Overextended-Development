import React, { useState } from 'react';
import useNuiEvent from '../../hooks/useNuiEvent';
import InventoryControl from './InventoryControl';
import MinimalCraftingControl from './MinimalCraftingControl';
import InventoryHotbar from './InventoryHotbar';
import { useAppDispatch } from '../../store';
import { refreshSlots, setAdditionalMetadata, setupInventory } from '../../store/inventory';
import { useExitListener } from '../../hooks/useExitListener';
import type { Inventory as InventoryProps } from '../../typings';
import type { Recipe } from '../../typings/recipe';
import { setRecipes, upsertRecipe, removeRecipe, clearRecipes } from '../../store/recipes';
import { setQueue, enqueue as enqueueJob, markDone as markJobDone, receiveJob as receiveJobAction, removeJob as removeQueueJob, clearQueue, startNext as startNextJob } from '../../store/queue';
import type { CraftingJob } from '../../typings/queue';
import CraftingInventory from './CraftingInventory';
import RightInventory from './RightInventory';
import LeftInventory from './LeftInventory';
import Tooltip from '../utils/Tooltip';
import { closeTooltip } from '../../store/tooltip';
import InventoryContext from './InventoryContext';
import { closeContextMenu } from '../../store/contextMenu';
import Fade from '../utils/transitions/Fade';
import { mergeButtonsVis, setButtonsVis } from '../../store/buttonVisibility';
import StackedInventories from './StackedInventories';
type EnqueuePayload = {
    recipeId: string;
    recipeLabel: string;
    qty: number;
    durationSec: number;
    insertedAt?: number;
};
type CraftingQueueSetPayload = CraftingJob | CraftingJob[] | {
    jobs?: CraftingJob[];
    list?: CraftingJob[];
};
const normalizeJob = (j: any): CraftingJob => ({
    id: String(j.id),
    recipeId: String(j.recipeId),
    recipeLabel: j.recipeLabel ?? String(j.recipeId),
    qty: Number(j.qty ?? 1),
    durationSec: Number(j.durationSec ?? 0),
    insertedAt: Number(j.insertedAt ?? Math.floor(Date.now() / 1000)),
    startedAt: j.startedAt != null ? Number(j.startedAt) : undefined,
    finishedAt: j.finishedAt != null ? Number(j.finishedAt) : undefined,
    status: j.status === 'pending' ? 'queued' : j.status,
    isOwner: !!j.isOwner,
});
const Inventory: React.FC = () => {
    const [inventoryVisible, setInventoryVisible] = useState(false);
    const [craftingInventory, setCraftingInventory] = useState(false);
    const dispatch = useAppDispatch();
    useNuiEvent<boolean>('setInventoryVisible', setInventoryVisible);
    useNuiEvent<false>('closeInventory', () => {
        setInventoryVisible(false);
        dispatch(closeContextMenu());
        dispatch(closeTooltip());
        dispatch(clearRecipes());
        dispatch(clearQueue());
    });
    useExitListener(setInventoryVisible);
    useNuiEvent<{
        isCrafting?: boolean;
        leftInventory?: InventoryProps;
        rightInventory?: InventoryProps;
        buttonsVisibility?: {
            left?: Record<number, Record<number, boolean>>;
            right?: Record<number, Record<number, boolean>>;
        };
        recipes?: Recipe[] | Record<string, Recipe | undefined>;
        queues?: CraftingJob[];
    }>('setupInventory', (data) => {
        dispatch(setupInventory(data));
        setCraftingInventory(!!data.isCrafting);
        setButtonsVis(data.buttonsVisibility);
        if (data.recipes) {
            dispatch(setRecipes(data.recipes));
        }
        else {
            const maybe = (data.rightInventory as any)?.crafting?.recipes;
            if (Array.isArray(maybe))
                dispatch(setRecipes(maybe));
        }
        if (data.queues) {
            dispatch(setQueue(data.queues));
        }
        else {
            const maybeQueue = (data.rightInventory as any)?.crafting?.queues;
            if (Array.isArray(maybeQueue))
                dispatch(setQueue(maybeQueue));
        }
        !inventoryVisible && setInventoryVisible(true);
    });
    useNuiEvent('refreshSlots', (data) => dispatch(refreshSlots(data)));
    useNuiEvent<{
        left?: Record<number, Record<number, boolean> | {}>;
    }>('updateButtonsVisibility', (patch) => {
        if (patch?.left)
            mergeButtonsVis('left', patch.left);
    });
    useNuiEvent('displayMetadata', (data: Array<{
        metadata: string;
        value: string;
    }>) => {
        dispatch(setAdditionalMetadata(data));
    });
    useNuiEvent<Recipe[] | Record<string, Recipe | undefined>>('recipes:set', (list) => dispatch(setRecipes(list)));
    useNuiEvent<Recipe>('recipes:upsert', (r) => dispatch(upsertRecipe(r)));
    useNuiEvent<string>('recipes:remove', (id) => dispatch(removeRecipe(id)));
    useNuiEvent('recipes:clear', () => dispatch(clearRecipes()));
    useNuiEvent<CraftingJob[]>('queue:set', (list) => dispatch(setQueue(list)));
    useNuiEvent<EnqueuePayload>('queue:enqueue', (payload) => dispatch(enqueueJob(payload)));
    useNuiEvent<{
        id: string;
        finishedAt?: number;
    }>('queue:markDone', (p) => dispatch(markJobDone(p)));
    useNuiEvent<{
        id: string;
    }>('queue:receive', (p) => dispatch(receiveJobAction(p)));
    useNuiEvent<{
        id: string;
    }>('queue:remove', (p) => dispatch(removeQueueJob(p)));
    useNuiEvent('queue:clear', () => dispatch(clearQueue()));
    useNuiEvent('queue:startNext', () => dispatch(startNextJob()));
    useNuiEvent<CraftingQueueSetPayload>('crafting:queue:set', (payload) => {
        let raw: any[] = [];
        if (Array.isArray(payload))
            raw = payload;
        else if (payload && typeof payload === 'object' && ('jobs' in payload || 'list' in payload)) {
            raw = (payload as any).jobs ?? (payload as any).list ?? [];
        }
        else if (payload && typeof payload === 'object') {
            raw = [payload];
        }
        const jobs = raw.map(normalizeJob);
        dispatch(setQueue(jobs));
    });
    return (<>
      <Fade in={inventoryVisible}>
        <div className={`inventory-wrapper ${craftingInventory ? 'crafting' : ''}`}>
          {craftingInventory ? <StackedInventories /> : <LeftInventory />}

          {craftingInventory ? (<>
              <MinimalCraftingControl />
              <CraftingInventory />
            </>) : (<>
              <InventoryControl />
              <RightInventory />
            </>)}

          <Tooltip />
          <InventoryContext />
        </div>
      </Fade>
      <InventoryHotbar />
    </>);
};
export default Inventory;
