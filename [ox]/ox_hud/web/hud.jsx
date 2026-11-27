import React, { useEffect, useState, useRef } from 'react';
import { createRoot } from 'react-dom/client';
import { DEFAULT_THEME, MantineProvider, RingProgress, Text, ThemeIcon, Paper, Switch, Button, Stack, Transition, useMantineTheme } from '@mantine/core';
import { FontAwesomeIcon } from '@fortawesome/react-fontawesome';
import { faDroplet, faGasPump, faHeartPulse, faMicrophone, faShieldHalved, faUtensils, faWalkieTalkie } from '@fortawesome/free-solid-svg-icons';

function Reveal({ visible, children }) {
  const content = useRef(children);
  if (visible) content.current = children;
  return <Transition mounted={visible} transition="fade" duration={180}>{(style) => <div style={style}>{content.current}</div>}</Transition>;
}

function Meter({ label, icon, value, color }) {
  const theme = useMantineTheme();
  const low = label !== 'Armour' && value <= 20;

  return (
    <div className="meter" role="meter" aria-label={label} aria-valuemin={0} aria-valuemax={100} aria-valuenow={value}>
      <span className="meter-value">{value}</span>
      <RingProgress
        aria-hidden="true"
        size={48}
        thickness={3}
        roundCaps
        sections={[{ value, color: low ? theme.colors.red[4] : color }]}
        label={<FontAwesomeIcon icon={icon} />}
      />
    </div>
  );
}

function Hud({ data, unit, map }) {
  const theme = useMantineTheme();
  const accent = theme.fn.primaryColor();
  const { health, armour, food, water, voice, voiceRange, speed, fuel, inset, gear, heading, clock, date, navigation } = data;
  const voiceLabel = voice === 'radio' ? 'Transmitting on radio' : voice === 'talking' ? 'Talking' : 'Voice idle';

  const nav = navigation ? JSON.parse(navigation) : null;
  const lastHeading = useRef(0);
  if (typeof heading === 'number') lastHeading.current = heading;
  const degrees = lastHeading.current;
  const cardinal = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'][Math.round(degrees / 45) % 8];
  const arrows = { 3: '↰', 4: '↱', 5: '↑', 6: '↰', 7: '↱' };

  return (
    <main className="hud" style={{ '--inset': `${inset}%`, '--accent': accent, '--surface': theme.colors.dark[8], '--text': '#ffffff', '--shadow': theme.shadows.sm, '--muted': '#ffffff', '--line': theme.colors.dark[4] }}>
      <div className="topline">
        <Transition mounted={typeof heading === 'number'} transition="fade" duration={180}>{(style) => <div className="compass" style={style}><span className="compass-side compass-street">{data.street}</span><span className="compass-box">{degrees}° {cardinal}</span><span className="compass-side compass-zone">{data.zone}</span></div>}</Transition>
        <Transition mounted={!!clock} transition="fade" duration={180}>{(style) => <div className="clock" style={style}><strong>{clock || data.lastClock}</strong><span>{date || data.lastDate}</span></div>}</Transition>
      </div>
      <Reveal visible={!!nav}>{nav && <section className="navigation" style={map ? { left: `${map.x * 100}%`, bottom: `calc(${(1 - map.y) * 100}% + 10px)`, width: `${map.w * 100}%` } : undefined} aria-label="Navigation"><span className="nav-arrow">{arrows[nav.direction] ?? '↑'}</span><div><strong>{nav.instruction}</strong><span>{nav.distance >= 1000 ? (nav.distance / 1000).toFixed(1) + ' km' : nav.distance + ' m'}</span></div></section>}</Reveal>
      <section className="vitals" aria-label="Player status">
        <Meter label="Health" icon={faHeartPulse} value={health} color={theme.colors.teal[4]} />
        {armour > 0 && <Meter label="Armour" icon={faShieldHalved} value={armour} color={theme.colors.indigo[3]} />}
        {typeof food === 'number' && <Meter label="Food" icon={faUtensils} value={food} color={theme.colors.yellow[4]} />}
        {typeof water === 'number' && <Meter label="Water" icon={faDroplet} value={water} color={theme.colors.cyan[4]} />}
        <span className="voice" data-active={voice !== 'idle'} role="img" aria-label={voiceRange ? `${voiceLabel}, ${voiceRange}` : voiceLabel}>
          <ThemeIcon size={24} radius="xl" variant="transparent" color={voice === 'idle' ? 'dark.0' : theme.primaryColor}>
            <FontAwesomeIcon icon={voice === 'radio' ? faWalkieTalkie : faMicrophone} />
          </ThemeIcon>
        </span>
      </section>
      <Reveal visible={typeof speed === 'number'}>{typeof speed === 'number' && (
        <section className="vehicle" aria-label="Vehicle status">
          <span className="gear" aria-label={`Gear ${gear}`}>{gear}</span>
          <div className="speed" aria-label={`Speed ${speed} ${unit}`}>
            <Text component="span" className="speed-value" weight={700}>{speed}</Text>
            <Text component="span" className="speed-unit" weight={700}>{unit}</Text>
          </div>
          {typeof fuel === 'number' && <Meter label="Fuel" icon={faGasPump} value={fuel} color={theme.colors.orange[4]} />}
        </section>
      )}</Reveal>
    </main>
  );
}

async function nui(action, data = {}) {
  const response = await fetch(`https://${GetParentResourceName()}/${action}`, {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data),
  });
  return response.json();
}

function App() {
  const [map, setMap] = useState(null);
  const [menu, setMenu] = useState(false);
  const [settings, setSettings] = useState({});
  const [data, setData] = useState(null);
  const [config, setConfig] = useState({});

  useEffect(() => {
    function update({ data: message }) {
      if (message?.action === 'ox_hud:update') setData((current) => ({ ...current, ...message.data, lastClock: message.data.clock || current?.lastClock, lastDate: message.data.date || current?.lastDate }));
      if (message?.action === 'ox_hud:map') setMap(message.data);
      if (message?.action === 'ox_hud:menu') { setMenu(message.data); setSettings(message.settings); }
    }

    window.addEventListener('message', update);
    if (typeof GetParentResourceName === 'function') {
      nui('map').then(setMap).catch(console.error);
      fetch(`https://${GetParentResourceName()}/ready`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: '{}',
      })
        .then((response) => response.json())
        .then(setConfig)
        .catch((error) => console.error('ox_hud NUI initialization failed', error));
    }

    return () => window.removeEventListener('message', update);
  }, []);

  async function close() { await nui('close'); setMenu(false); }
  async function change(key, value) {
    const next = { ...settings, [key]: value };
    setSettings(next);
    const result = await nui('settings', next);
    setConfig((current) => ({ ...current, ...result }));
  }
  useEffect(() => {
    const escape = (event) => { if (event.key === 'Escape' && menu) close(); };
    window.addEventListener('keydown', escape);
    return () => window.removeEventListener('keydown', escape);
  }, [menu]);

  const primaryColor = Object.hasOwn(DEFAULT_THEME.colors, config.primaryColor) ? config.primaryColor : 'blue';
  const primaryShade = Number.isInteger(config.primaryShade) ? Math.max(0, Math.min(9, config.primaryShade)) : 8;

  return (
    <MantineProvider theme={{ colorScheme: 'dark', fontFamily: 'Roboto, sans-serif', colors: { dark: ['#ffffff', '#ffffff', '#ffffff', '#5c5f66', '#373a40', '#2c2e33', '#25262b', '#1a1b1e', '#141517', '#101113'] }, shadows: { sm: '1px 1px 3px rgba(0, 0, 0, 0.5)' }, primaryColor, primaryShade }}>
      <Transition mounted={!!data?.visible} transition="fade" duration={180}>{(style) => <div style={style}><Hud data={data} map={map} unit={config.speedUnit ?? 'km/h'} /></div>}</Transition>
      <Transition mounted={menu} transition="slide-left" duration={180}>{(style) => <Paper style={{ ...style, pointerEvents: menu ? 'auto' : 'none' }} className="hud-menu" p="lg" radius="md" shadow="sm"><Stack spacing="md"><Text weight={700} size="lg">HUD settings</Text>
        {[['hidden', 'Hide HUD'], ['compass', 'Compass'], ['clock', 'Time and date'], ['mph', 'Use miles per hour']].map(([key, label]) => <Switch key={key} label={label} checked={!!settings[key]} onChange={(event) => change(key, event.currentTarget.checked)} />)}
        <Button onClick={close}>Done</Button></Stack></Paper>}</Transition>
    </MantineProvider>
  );
}

createRoot(document.getElementById('root')).render(<App />);
