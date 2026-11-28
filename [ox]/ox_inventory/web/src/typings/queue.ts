export type CraftingStatus = 'queued' | 'in_progress' | 'done' | 'received';
export interface CraftingJob {
    id: string;
    recipeId: string;
    recipeLabel: string;
    qty: number;
    insertedAt: number;
    startedAt?: number;
    finishedAt?: number;
    durationSec: number;
    status: CraftingStatus;
    isOwner?: boolean;
}
