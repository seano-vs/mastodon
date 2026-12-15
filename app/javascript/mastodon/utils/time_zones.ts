export const browserTimeZone = () =>
  Intl.DateTimeFormat().resolvedOptions().timeZone;

// The browser may not know every time zone the server does
export const isKnownTimeZone = (timeZone: string) => {
  try {
    new Intl.DateTimeFormat(undefined, { timeZone });
    return true;
  } catch {
    return false;
  }
};

export const knownTimeZone = (timeZone: string | null | undefined) =>
  timeZone && isKnownTimeZone(timeZone) ? timeZone : undefined;

/**
 * Every time zone the browser knows, always including `current`. Firefox
 * before 93 cannot list them, and only gets `current`.
 */
export const selectableTimeZones = (current: string) => {
  const timeZones =
    'supportedValuesOf' in Intl ? Intl.supportedValuesOf('timeZone') : [];

  return timeZones.includes(current) ? timeZones : [current, ...timeZones];
};
