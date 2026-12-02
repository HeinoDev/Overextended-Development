<script>
  import { onMount } from 'svelte';

  let visible = $state(false);
  let characters = $state([]);
  let selected = $state(null);
  let pending = $state(false);
  let error = $state(false);
  let revision = 0;
  const current = $derived(characters.find(character => character.slot === selected));

  async function request(action, data = {}) {
    const response = await fetch(`https://${GetParentResourceName()}/${action}`, {
      method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data),
    });
    if (!response.ok) throw new Error('NUI request failed');
    return response.json();
  }

  async function select(action, slot) {
    if (pending || !visible || slot === null || (action === 'focus' && slot === selected)) return;
    const currentRevision = revision;
    pending = true;
    error = false;
    try {
      const result = await request(action, { slot });
      if (currentRevision !== revision) return;
      if (!result.success) throw new Error('Selection rejected');
      if (action === 'focus') selected = slot;
    } catch (failure) {
      console.error('Character selection request failed', failure);
      if (currentRevision === revision && visible) error = true;
    } finally {
      if (currentRevision === revision) pending = false;
    }
  }

  onMount(() => {
    function receive({ data }) {
      if (data?.action === 'characters:hide') {
        revision++;
        visible = false;
        return;
      }
      if (data?.action !== 'characters:show') return;
      revision++;
      characters = data.characters;
      selected = data.selected;
      pending = false;
      error = false;
      visible = true;
    }
    window.addEventListener('message', receive);
    if (typeof GetParentResourceName === 'function') {
      request('ready').catch(failure => console.error('Character selector readiness failed', failure));
    }
    return () => window.removeEventListener('message', receive);
  });
</script>

<main id="selector" hidden={!visible} aria-label="Karaktervalg">
  <header><span class="eyebrow">KARAKTERVALG</span><h1>Dine karakterer</h1><p>Vælg, hvem du vil spille som.</p></header>
  <section class="selection">
    <div id="characters" role="group" aria-label="Dine karakterer">
      {#each characters as character (character.slot)}
        <button type="button" class="card" class:empty={character.empty} data-slot={character.slot}
          aria-pressed={character.slot === selected} disabled={pending} onclick={() => select('focus', character.slot)}>
          <span class="caption">{character.empty ? '+' : 'Karakter'}</span>
          <strong>{character.name}</strong>
        </button>
      {/each}
    </div>
    <div class="actions">
      <span id="selected-name">{current?.empty ? 'En ny begyndelse' : current?.name ?? ''}</span>
      <button id="play" type="button" disabled={pending || !current} onclick={() => select('play', selected)}>{current?.empty ? 'Opret karakter' : 'Spil'}</button>
    </div>
  </section>
  <p id="error" role="alert" hidden={!error}>Kunne ikke vælge karakteren. Prøv igen.</p>
</main>
