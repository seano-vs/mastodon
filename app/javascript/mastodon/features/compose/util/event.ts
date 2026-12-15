import type { ApiEventJSON } from '@/mastodon/api_types/events';
import { browserTimeZone, knownTimeZone } from '@/mastodon/utils/time_zones';

/**
 * The event as it is edited in the compose form. Dates and times are kept
 * as the raw values of the native `date` and `time` inputs, as a wall-clock
 * time in the event's time zone. The end is optional, and left empty when
 * there is none.
 */
export interface ComposeEvent {
  name: string;
  date: string;
  time: string;
  end_date: string;
  end_time: string;
  time_zone: string;
  online: boolean;
  // A link to the event when it is online
  location: string;
  cancelled: boolean;
}

export type ComposeEventParams = Pick<
  ApiEventJSON,
  'name' | 'starts_at' | 'ends_at' | 'online'
> & {
  time_zone: string;
  location: string;
  state: 'scheduled' | 'cancelled';
};

const HOUR = 60 * 60 * 1000;

const wallClockParts = (date: Date, timeZone: string) => {
  const parts = new Intl.DateTimeFormat('en-US', {
    timeZone,
    hourCycle: 'h23',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
  }).formatToParts(date);

  const part = (type: Intl.DateTimeFormatPartTypes) =>
    parts.find((p) => p.type === type)?.value ?? '';

  return {
    date: `${part('year')}-${part('month')}-${part('day')}`,
    time: `${part('hour')}:${part('minute')}`,
  };
};

// How far the time zone's wall clock is ahead of UTC at the given moment
const timeZoneOffset = (date: Date, timeZone: string) => {
  const { date: day, time } = wallClockParts(date, timeZone);
  return (
    Date.parse(`${day}T${time}Z`) - Math.floor(date.getTime() / 60000) * 60000
  );
};

/**
 * Splits an ISO timestamp into values for the `date` and `time` inputs,
 * in the given time zone.
 */
export function startsAtToInputs(
  startsAt: string | Date,
  timeZone = browserTimeZone(),
) {
  return wallClockParts(new Date(startsAt), timeZone);
}

/**
 * Converts the `date` and `time` inputs, a wall-clock time in the given time
 * zone, to a UTC timestamp. A second pass accounts for the offset changing
 * around daylight saving time transitions.
 */
export function inputsToStartsAt(date: string, time: string, timeZone: string) {
  const wallClock = Date.parse(`${date}T${time}Z`);
  const firstGuess = wallClock - timeZoneOffset(new Date(wallClock), timeZone);
  return new Date(
    wallClock - timeZoneOffset(new Date(firstGuess), timeZone),
  ).toISOString();
}

export function emptyComposeEvent(now = new Date()): ComposeEvent {
  // Default to the same time tomorrow, rounded up to the next full hour
  const startsAt = new Date(now);
  startsAt.setDate(startsAt.getDate() + 1);
  startsAt.setHours(startsAt.getHours() + 1, 0, 0, 0);

  return {
    name: '',
    location: '',
    online: false,
    cancelled: false,
    time_zone: browserTimeZone(),
    end_date: '',
    end_time: '',
    ...startsAtToInputs(startsAt),
  };
}

// Either field, so that clearing one does not remove both
export const hasEndTime = (event: ComposeEvent) =>
  !!event.end_date || !!event.end_time;

/**
 * A suggested end, an hour after the start, for when one gets added
 */
export function defaultEndInputs(event: ComposeEvent) {
  const end = new Date(Date.parse(`${event.date}T${event.time}Z`) + HOUR);

  if (Number.isNaN(end.getTime())) {
    return { end_date: event.date, end_time: event.time };
  }

  const iso = end.toISOString();
  return { end_date: iso.slice(0, 10), end_time: iso.slice(11, 16) };
}

export function composeEventEndsBeforeStart(event: ComposeEvent) {
  return (
    hasEndTime(event) &&
    Date.parse(`${event.end_date}T${event.end_time}Z`) <=
      Date.parse(`${event.date}T${event.time}Z`)
  );
}

/**
 * Prepares an existing event for editing, keeping its time zone so that
 * editing it elsewhere does not move it
 */
export function composeEventFromApi(event: ApiEventJSON): ComposeEvent {
  const timeZone = knownTimeZone(event.time_zone) ?? browserTimeZone();

  const end = event.ends_at
    ? startsAtToInputs(event.ends_at, timeZone)
    : { date: '', time: '' };

  return {
    name: event.name,
    location: event.location ?? '',
    online: event.online,
    cancelled: event.state === 'cancelled',
    time_zone: timeZone,
    end_date: end.date,
    end_time: end.time,
    ...startsAtToInputs(event.starts_at, timeZone),
  };
}

export function composeEventToParams(event: ComposeEvent): ComposeEventParams {
  return {
    name: event.name,
    starts_at: inputsToStartsAt(event.date, event.time, event.time_zone),
    ends_at: hasEndTime(event)
      ? inputsToStartsAt(event.end_date, event.end_time, event.time_zone)
      : null,
    time_zone: event.time_zone,
    online: event.online,
    location: event.location,
    state: event.cancelled ? 'cancelled' : 'scheduled',
  };
}

const isDateTime = (date: string, time: string) =>
  !Number.isNaN(Date.parse(`${date}T${time}Z`));

const isWebLink = (value: string) => {
  try {
    return ['http:', 'https:'].includes(new URL(value).protocol);
  } catch {
    return false;
  }
};

export function isComposeEventComplete(event: ComposeEvent) {
  return (
    event.name.trim().length > 0 &&
    isDateTime(event.date, event.time) &&
    (!hasEndTime(event) || isDateTime(event.end_date, event.end_time)) &&
    (!event.online || !event.location || isWebLink(event.location))
  );
}
