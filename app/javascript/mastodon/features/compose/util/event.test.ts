import type { ApiEventJSON } from '@/mastodon/api_types/events';
import { browserTimeZone } from '@/mastodon/utils/time_zones';

import {
  composeEventEndsBeforeStart,
  composeEventFromApi,
  composeEventToParams,
  defaultEndInputs,
  emptyComposeEvent,
  inputsToStartsAt,
  isComposeEventComplete,
  startsAtToInputs,
} from './event';
import type { ComposeEvent } from './event';

const apiEvent: ApiEventJSON = {
  name: 'Summer concert',
  starts_at: '2026-07-04T23:00:00.000Z',
  ends_at: null,
  time_zone: 'America/New_York',
  location: null,
  online: false,
  state: 'scheduled',
  participants_count: null,
  joinable: true,
};

const composeEvent: ComposeEvent = {
  name: 'Summer concert',
  location: '',
  online: false,
  cancelled: false,
  time_zone: 'America/New_York',
  date: '2026-12-31',
  time: '20:00',
  end_date: '',
  end_time: '',
};

describe('emptyComposeEvent', () => {
  test('defaults to the same time tomorrow, rounded up to the next full hour', () => {
    expect(emptyComposeEvent(new Date(2026, 10, 23, 14, 35))).toEqual({
      name: '',
      location: '',
      online: false,
      cancelled: false,
      time_zone: browserTimeZone(),
      date: '2026-11-24',
      time: '15:00',
      end_date: '',
      end_time: '',
    });
  });
});

describe('startsAtToInputs', () => {
  test('splits a timestamp in the given time zone', () => {
    expect(
      startsAtToInputs('2026-12-05T15:30:00.000Z', 'America/New_York'),
    ).toEqual({ date: '2026-12-05', time: '10:30' });
    expect(
      startsAtToInputs('2026-12-05T15:30:00.000Z', 'Asia/Kolkata'),
    ).toEqual({ date: '2026-12-05', time: '21:00' });
  });

  test('uses 00 for midnight', () => {
    expect(
      startsAtToInputs('2026-12-05T05:00:00.000Z', 'America/New_York'),
    ).toEqual({ date: '2026-12-05', time: '00:00' });
  });
});

describe('inputsToStartsAt', () => {
  test('converts a wall-clock time in the given time zone to UTC', () => {
    expect(inputsToStartsAt('2026-12-05', '10:30', 'America/New_York')).toBe(
      '2026-12-05T15:30:00.000Z',
    );
    expect(inputsToStartsAt('2026-07-04', '21:00', 'America/New_York')).toBe(
      '2026-07-05T01:00:00.000Z',
    );
  });

  test('handles the days daylight saving time starts and ends', () => {
    expect(inputsToStartsAt('2026-03-08', '12:00', 'America/New_York')).toBe(
      '2026-03-08T16:00:00.000Z',
    );
    expect(inputsToStartsAt('2026-11-01', '12:00', 'America/New_York')).toBe(
      '2026-11-01T17:00:00.000Z',
    );
  });

  test('round-trips with startsAtToInputs', () => {
    const { date, time } = startsAtToInputs(
      '2026-12-31T23:05:00.000Z',
      'Asia/Kolkata',
    );

    expect(inputsToStartsAt(date, time, 'Asia/Kolkata')).toBe(
      '2026-12-31T23:05:00.000Z',
    );
  });
});

describe('composeEventFromApi', () => {
  test("keeps the event's own time zone", () => {
    expect(
      composeEventFromApi({ ...apiEvent, ends_at: '2026-07-05T01:00:00.000Z' }),
    ).toEqual({
      name: 'Summer concert',
      location: '',
      online: false,
      cancelled: false,
      time_zone: 'America/New_York',
      date: '2026-07-04',
      time: '19:00',
      end_date: '2026-07-04',
      end_time: '21:00',
    });
  });

  test("falls back to the browser's time zone", () => {
    expect(
      composeEventFromApi({ ...apiEvent, time_zone: null }).time_zone,
    ).toBe(browserTimeZone());
  });

  test('does not change the event when saved again', () => {
    const events: ApiEventJSON[] = [
      { ...apiEvent, location: 'Prospect Park Bandshell' },
      { ...apiEvent, ends_at: '2026-07-05T01:00:00.000Z' },
      {
        ...apiEvent,
        online: true,
        location: 'https://meet.example.com/nyc-parks',
        state: 'cancelled',
      },
    ];

    events.forEach((event) => {
      expect(composeEventToParams(composeEventFromApi(event))).toEqual({
        ...event,
        // RSVPs are not edited with the event
        participants_count: undefined,
        joinable: undefined,
        location: event.location ?? '',
      });
    });
  });
});

describe('defaultEndInputs', () => {
  test('suggests an end an hour after the start', () => {
    expect(defaultEndInputs(composeEvent)).toEqual({
      end_date: '2026-12-31',
      end_time: '21:00',
    });
  });

  test('moves to the next day when needed', () => {
    expect(defaultEndInputs({ ...composeEvent, time: '23:30' })).toEqual({
      end_date: '2027-01-01',
      end_time: '00:30',
    });
  });
});

describe('composeEventEndsBeforeStart', () => {
  test('is false without an end', () => {
    expect(composeEventEndsBeforeStart(composeEvent)).toBe(false);
  });

  test('compares the start and end', () => {
    expect(
      composeEventEndsBeforeStart({
        ...composeEvent,
        end_date: '2026-12-31',
        end_time: '19:00',
      }),
    ).toBe(true);
    expect(
      composeEventEndsBeforeStart({
        ...composeEvent,
        end_date: '2027-01-01',
        end_time: '01:00',
      }),
    ).toBe(false);
  });
});

describe('isComposeEventComplete', () => {
  const event = composeEvent;

  test('requires a title', () => {
    expect(isComposeEventComplete(event)).toBe(true);
    expect(isComposeEventComplete({ ...event, name: '  ' })).toBe(false);
  });

  test('requires a date and a time', () => {
    expect(isComposeEventComplete({ ...event, date: '' })).toBe(false);
    expect(isComposeEventComplete({ ...event, time: '' })).toBe(false);
  });

  test('requires both parts of an end, when there is one', () => {
    expect(
      isComposeEventComplete({
        ...event,
        end_date: '2026-12-31',
        end_time: '',
      }),
    ).toBe(false);
  });

  test('requires the link of an online event to be a web link', () => {
    const online = { ...event, online: true };

    expect(isComposeEventComplete({ ...online, location: '' })).toBe(true);
    expect(
      isComposeEventComplete({
        ...online,
        location: 'https://meet.example.com',
      }),
    ).toBe(true);
    expect(isComposeEventComplete({ ...online, location: 'meet' })).toBe(false);
  });
});
