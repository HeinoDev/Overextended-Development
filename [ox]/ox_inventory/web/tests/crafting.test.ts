import { expect, mock, test } from 'bun:test';
const request = mock(async () => true);
mock.module('../src/store', () => ({ store: { getState: () => ({ inventory: { itemAmount: 3 } }) } }));
mock.module('../src/utils/fetchNui', () => ({ fetchNui: request }));
const { onCraft } = await import('../src/dnd/onCraft');
test('crafting uses the existing Lua callback and selected quantity', async () => {
    await onCraft({ inventory: 'crafting', item: { slot: 2, name: 'bread' } }, { inventory: 'player', item: { slot: 5 } });
    expect(request).toHaveBeenCalledWith('craftItem', { fromSlot: 2, toSlot: 5, count: 3 });
    request.mockClear();
    await onCraft({ inventory: 'crafting', item: { slot: 2, name: 'bread' } }, { inventory: 'shop', item: { slot: 5 } });
    expect(request).not.toHaveBeenCalled();
});
