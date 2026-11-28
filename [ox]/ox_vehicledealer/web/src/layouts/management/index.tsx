import { AppShell, Center, Transition } from '@mantine/core';
import { Routes, Route } from 'react-router-dom';
import { useNuiEvent } from '../../hooks/useNuiEvent';
import { useAppDispatch, useAppSelector } from '../../state';
import Nav from './components/nav';
import Stock from './views/stock';
import Gallery from './views/gallery';

const Management: React.FC = () => {
  const dispatch = useAppDispatch();
  const visible = useAppSelector((state) => state.visibility.management);

  useNuiEvent(
    'setManagementVisible',
    (data: { model: string; plate: string; price: number; gallery: boolean; id: number }[]) => {
      const convertedData = dispatch.vehicleStock.convertToStock(data);
      dispatch.vehicleStock.setVehicleStock(convertedData);
      dispatch.visibility.setManagementVisible(true);
    }
  );


  return (
    <Center sx={{ height: '100%', position: 'fixed', inset: 0, width: '100%', pointerEvents: 'none' }}>
      <Transition transition="slide-up" mounted={visible} duration={180} exitDuration={150}>
        {(style) => (
          <AppShell
            style={{ ...style, pointerEvents: 'auto' }}
            padding={0}
            fixed={false}
            styles={(theme) => ({
              main: {
                backgroundColor: theme.colors.dark[8],
                width: 900,
                height: 600,
                borderTopRightRadius: theme.radius.sm,
                borderBottomRightRadius: theme.radius.sm,
              },
            })}
            navbar={<Nav />}
          >
            <Routes>
              <Route path="/" element={<Stock />} />
              <Route path="/gallery" element={<Gallery />} />
            </Routes>
          </AppShell>
        )}
      </Transition>
    </Center>
  );
};

export default Management;
