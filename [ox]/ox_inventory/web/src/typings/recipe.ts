export interface Ingredient {
    name: string;
    label?: string;
    count: number;
    image?: string;
    isUnlocking?: string;
    metadata?: {
        [key: string]: any;
    };
}
export interface Recipe {
    id: string;
    label: string;
    time: number;
    image?: string;
    learned?: boolean;
    hidden?: boolean;
    amountPerCraft?: number;
    ingredients: Ingredient[];
    badgeCount?: number;
    cashCost?: number;
}
export type RecipesMap = Record<string, Recipe | undefined>;
