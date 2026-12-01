<script>
	let voice = $state({
		uiEnabled: true,
		voiceModes: [],
		voiceMode: 0,
		radioChannel: 0,
		radioEnabled: true,
		radioMembers: [],
		usingRadio: false,
		callInfo: 0,
		talking: false,
	});
	let audioOn;
	let audioOff;

	function receive({ data }) {
		for (const key of ['uiEnabled', 'voiceMode', 'radioChannel', 'radioEnabled', 'radioMembers', 'callInfo', 'usingRadio']) {
			if (data[key] !== undefined) voice[key] = data[key];
		}

		if (data.voiceModes !== undefined) {
			voice.voiceModes = [...JSON.parse(data.voiceModes), [0, 'Custom']];
		}
		if (data.talking !== undefined && !voice.usingRadio) voice.talking = data.talking;

		if (!voice.radioEnabled || voice.radioChannel === 0) return;
		const click = data.sound === 'audio_on' ? audioOn : data.sound === 'audio_off' ? audioOff : null;
		if (click) {
			click.load();
			click.volume = data.volume;
			click.play().catch(() => {});
		}
	}
</script>

<svelte:window onmessage={receive} />

<audio bind:this={audioOn} src="mic_click_on.ogg"></audio>
<audio bind:this={audioOff} src="mic_click_off.ogg"></audio>
{#if voice.uiEnabled}
	<div class="voiceInfo">
		{#if voice.callInfo !== 0}
			<p class:talking={voice.talking}>[Call]</p>
		{/if}
		{#if voice.radioEnabled && voice.radioChannel !== 0}
			<p class:talking={voice.usingRadio}>{voice.radioChannel} Mhz [Radio]</p>
			{#each voice.radioMembers as member (member.id)}
				<p class:talking={member.talking}>{member.name}</p>
			{/each}
		{/if}
		{#if voice.voiceModes[voice.voiceMode]}
			<p class:talking={voice.talking}>{voice.voiceModes[voice.voiceMode][0]} [Range]</p>
		{/if}
	</div>
{/if}

<style>
.voiceInfo {
	font-family: Avenir, Helvetica, Arial, sans-serif;
	position: fixed;
	text-align: right;
	bottom: 5px;
	padding: 0;
	right: 5px;
	font-size: 12px;
	font-weight: bold;
	color: rgb(148, 150, 151);
	text-shadow: 1.25px 0 0 #000, 0 -1.25px 0 #000, 0 1.25px 0 #000,
		-1.25px 0 0 #000;
}
.talking {
	color: rgba(255, 255, 255, 0.822);
}
p {
	margin: 0;
}
</style>
