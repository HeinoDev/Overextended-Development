import { createSlice, PayloadAction, createSelector, nanoid } from '@reduxjs/toolkit';
import type { RootState } from '.';
import type { CraftingJob } from '../typings/queue';
type QueueState = {
    byId: Record<string, CraftingJob>;
    order: string[];
};
const initialState: QueueState = { byId: {}, order: [] };
type EnqueuePayload = {
    recipeId: string;
    recipeLabel: string;
    qty: number;
    durationSec: number;
    insertedAt?: number;
    isOwner?: boolean;
};
const nowSec = () => Math.floor(Date.now() / 1000);
const queueSlice = createSlice({
    name: 'queue',
    initialState,
    reducers: {
        setQueue(state, action: PayloadAction<CraftingJob[]>) {
            state.byId = {};
            state.order = [];
            for (const raw of action.payload) {
                const j: CraftingJob = { ...raw, status: raw.status, isOwner: !!raw.isOwner };
                state.byId[j.id] = j;
                state.order.push(j.id);
            }
        },
        enqueue(state, action: PayloadAction<EnqueuePayload>) {
            const id = nanoid();
            const insertedAt = action.payload.insertedAt ?? nowSec();
            state.byId[id] = {
                id,
                recipeId: action.payload.recipeId,
                recipeLabel: action.payload.recipeLabel,
                qty: action.payload.qty,
                durationSec: action.payload.durationSec,
                isOwner: action.payload.isOwner ?? false,
                insertedAt,
                status: 'queued',
            };
            state.order.push(id);
        },
        startNext(state) {
            const alreadyRunning = state.order.some((id) => state.byId[id]?.status === 'in_progress');
            if (alreadyRunning)
                return;
            const next = state.order
                .map((id) => state.byId[id])
                .find((j) => j && j.status === 'queued');
            if (!next)
                return;
            next.status = 'in_progress';
            next.startedAt = nowSec();
        },
        markDone(state, action: PayloadAction<{
            id: string;
            finishedAt?: number;
        }>) {
            const j = state.byId[action.payload.id];
            if (!j)
                return;
            j.status = 'done';
            j.finishedAt = action.payload.finishedAt ?? nowSec();
        },
        receiveJob(state, action: PayloadAction<{
            id: string;
        }>) {
            const j = state.byId[action.payload.id];
            if (!j)
                return;
            j.status = 'received';
        },
        removeJob(state, action: PayloadAction<{
            id: string;
        }>) {
            const id = action.payload.id;
            delete state.byId[id];
            state.order = state.order.filter((x) => x !== id);
        },
        clearQueue(state) {
            state.byId = {};
            state.order = [];
        },
    },
});
export const { setQueue, enqueue, startNext, markDone, receiveJob, removeJob, clearQueue, } = queueSlice.actions;
export const selectQueueMap = (s: RootState) => s.queue.byId;
export const selectQueue = createSelector((s: RootState) => s.queue.order, (s: RootState) => s.queue.byId, (order, byId) => order.map((id) => byId[id]).filter(Boolean));
export const selectActiveJob = createSelector(selectQueue, (list) => list.find((j) => j.status === 'in_progress'));
export default queueSlice.reducer;
