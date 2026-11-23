import {
  browserTimeZone,
  composeEventFromApi,
  composeEventToParams,
  emptyComposeEvent,
  inputsToStartsAt,
  isComposeEventComplete,
  startsAtToInputs,
} from './event';

describe('emptyComposeEvent', () => {
  test('defaults to the same time tomorrow, rounded up to the next full hour', () => {
    expect(emptyComposeEvent(new Date(2026, 10, 23, 14, 35))).toEqual({
      name: '',
      location: '',
      time_zone: browserTimeZone(),
      date: '2026-11-24',
      time: '15:00',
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
      composeEventFromApi({
        name: 'Summer concert',
        starts_at: '2026-07-04T23:00:00.000Z',
        time_zone: 'America/New_York',
        location: null,
      }),
    ).toEqual({
      name: 'Summer concert',
      location: '',
      time_zone: 'America/New_York',
      date: '2026-07-04',
      time: '19:00',
    });
  });

  test("falls back to the browser's time zone", () => {
    expect(
      composeEventFromApi({
        name: 'Summer concert',
        starts_at: '2026-07-04T23:00:00.000Z',
        time_zone: null,
        location: null,
      }).time_zone,
    ).toBe(browserTimeZone());
  });

  test('does not move the event when saved again', () => {
    const event = {
      name: 'Summer concert',
      starts_at: '2026-07-04T23:00:00.000Z',
      time_zone: 'America/New_York',
      location: 'Prospect Park Bandshell',
    };

    expect(composeEventToParams(composeEventFromApi(event))).toEqual(event);
  });
});

describe('isComposeEventComplete', () => {
  const event = {
    name: 'Summer concert',
    location: '',
    time_zone: 'America/New_York',
    date: '2026-12-31',
    time: '20:00',
  };

  test('requires a title', () => {
    expect(isComposeEventComplete(event)).toBe(true);
    expect(isComposeEventComplete({ ...event, name: '  ' })).toBe(false);
  });

  test('requires a date and a time', () => {
    expect(isComposeEventComplete({ ...event, date: '' })).toBe(false);
    expect(isComposeEventComplete({ ...event, time: '' })).toBe(false);
  });
});
