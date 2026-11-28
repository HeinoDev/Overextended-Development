export type ItemButton = {
    id?: string;
    label: string;
    group?: string;
};
export type ItemData = {
    name: string;
    label: string;
    stack: boolean;
    usable: boolean;
    close: boolean;
    count: number;
    description?: string;
    buttons?: ItemButton[];
    ammoName?: string;
    image?: string;
};
