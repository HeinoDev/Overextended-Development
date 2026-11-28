import { createSlice, PayloadAction, createSelector } from '@reduxjs/toolkit';
import type { Recipe } from '../typings/recipe';
import type { RootState } from '.';
type RecipesState = {
    byId: Record<string, Recipe>;
    order: string[];
};
const initialState: RecipesState = { byId: {}, order: [] };
function normalize(input: Recipe[] | Record<string, Recipe | undefined>): Recipe[] {
    return Array.isArray(input) ? input : (Object.values(input).filter(Boolean) as Recipe[]);
}
const recipesSlice = createSlice({
    name: 'recipes',
    initialState,
    reducers: {
        setRecipes(state, action: PayloadAction<Recipe[] | Record<string, Recipe | undefined>>) {
            const list = normalize(action.payload);
            state.byId = {};
            state.order = [];
            for (const r of list) {
                state.byId[r.id] = r;
                state.order.push(r.id);
            }
        },
        upsertRecipe(state, action: PayloadAction<Recipe>) {
            const r = action.payload;
            state.byId[r.id] = r;
            if (!state.order.includes(r.id))
                state.order.push(r.id);
        },
        removeRecipe(state, action: PayloadAction<string>) {
            const id = action.payload;
            delete state.byId[id];
            state.order = state.order.filter((x) => x !== id);
        },
        clearRecipes(state) {
            state.byId = {};
            state.order = [];
        },
        setLearned(state, action: PayloadAction<{
            id: string;
            learned: boolean;
        }>) {
            const r = state.byId[action.payload.id];
            if (r)
                r.learned = action.payload.learned;
        },
        setBadgeCount(state, action: PayloadAction<{
            id: string;
            badgeCount: number;
        }>) {
            const r = state.byId[action.payload.id];
            if (r)
                r.badgeCount = action.payload.badgeCount;
        },
    },
});
export const { setRecipes, upsertRecipe, removeRecipe, clearRecipes, setLearned, setBadgeCount, } = recipesSlice.actions;
const selectRecipesOrder = (s: RootState) => s.recipes.order;
export const selectRecipesMap = (s: RootState) => s.recipes.byId;
export const selectRecipesAsArray = createSelector([selectRecipesOrder, selectRecipesMap], (order, byId) => order.map((id) => byId[id]).filter(Boolean) as Recipe[]);
export const selectRecipesSorted = createSelector([selectRecipesAsArray], (arr) => [...arr].sort((a, b) => a.label.localeCompare(b.label, 'da')));
export default recipesSlice.reducer;
