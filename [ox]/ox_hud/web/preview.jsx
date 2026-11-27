import React, { useState } from 'react';
import { createRoot } from 'react-dom/client';
import { ActionIcon, Drawer, Tooltip, Divider, Stack, Button } from '@mantine/core';
import { FontAwesomeIcon } from '@fortawesome/react-fontawesome';
import { faWrench } from '@fortawesome/free-solid-svg-icons';
import { App } from './hud';
import { debug, previewRequest } from './preview-events';

function Preview() {
  const [opened, setOpened] = useState(false);
  return <>
    <Tooltip label="Developer drawer" position="bottom">
      <ActionIcon aria-label="Open developer drawer" onClick={() => setOpened(true)} radius="xl" variant="filled" color="orange" size="xl" mr={50} mb={50} sx={{ position: 'absolute', bottom: 0, right: 0, width: 50, height: 50, pointerEvents: 'auto' }}>
        <FontAwesomeIcon icon={faWrench} fontSize={24} />
      </ActionIcon>
    </Tooltip>
    <Drawer position="left" onClose={() => setOpened(false)} opened={opened} title="Developer drawer" padding="xl" styles={{ root: { pointerEvents: 'auto' } }}>
      <Stack>
        <Divider />
        <Button fullWidth onClick={() => debug('foot')}>Show player HUD</Button>
        <Button fullWidth onClick={() => debug('vehicle')}>Show vehicle HUD</Button>
        <Divider />
        <Button fullWidth onClick={() => debug('low')}>Show low status</Button>
        <Button fullWidth onClick={() => debug('talking')}>Activate microphone</Button>
        <Button fullWidth onClick={() => debug('radio')}>Activate radio</Button>
        <Divider />
        <Button fullWidth onClick={() => debug('navigation')}>Show navigation</Button>
        <Divider />
        <Button fullWidth onClick={() => { debug('menu'); setOpened(false); }}>Open HUD settings</Button>
        <Button fullWidth onClick={() => debug('hide')}>Hide HUD</Button>
      </Stack>
    </Drawer>
  </>;
}

createRoot(document.getElementById('root')).render(<App request={previewRequest} Preview={Preview} />);
