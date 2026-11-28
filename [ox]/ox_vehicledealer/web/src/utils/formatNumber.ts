let currentLocale = 'en';
export const setMoneyLocale = (locale: string) => {
  currentLocale = locale;
};
export const formatNumber = (number: number) =>
  new Intl.NumberFormat(currentLocale === 'da' ? 'da-DK' : 'en-US', {
    style: 'currency',
    currency: currentLocale === 'da' ? 'DKK' : 'USD',
    maximumFractionDigits: 0,
  }).format(number);
