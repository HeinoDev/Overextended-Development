import { createModel } from '@rematch/core';
import { RootModel } from '.';
import { store } from '..';
import { fetchNui } from '../../utils/fetchNui';
import { VehicleData } from './vehicles';

interface SelectedVehicle extends VehicleData {
  model: string;
}

export const vehicleData = createModel<RootModel>()({
  state: {
    acceleration: 0,
    braking: 0,
    speed: 0,
    handling: 0,
    name: '',
    make: '',
    price: 0,
    seats: 0,
    doors: 0,
    class: 0,
    weapons: false,
  } as SelectedVehicle,

  reducers: {
    setState(state, payload: SelectedVehicle) {
      return (state = payload);
    },
  },
  effects: (dispatch) => ({
    getVehicleData(payload: string) {
      const data = store.getState().vehicles[payload];
      if (!data) return;
      const vehicle = { ...data, model: payload };
      dispatch.vehicleData.setState(vehicle);
      void fetchNui('clickVehicle', vehicle);
    },
    getSingleVehicle(payload: string) {
      return store.getState().vehicles[payload];
    },
  }),
});
