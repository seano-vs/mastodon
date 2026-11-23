import { useMemo } from 'react';

import { FormattedDate, FormattedMessage } from 'react-intl';
import type { FormatDateOptions } from 'react-intl';

import {
  CalendarBlankIcon,
  CalendarPlusIcon,
  MapPinIcon,
} from '@phosphor-icons/react';

import type { ApiEventJSON } from '@/mastodon/api_types/events';
import { eventToICalendar } from '@/mastodon/utils/icalendar';

import { Icon } from '../icon';

import classes from './event.module.scss';

const dateFormat: FormatDateOptions = {
  weekday: 'long',
  year: 'numeric',
  month: 'long',
  day: 'numeric',
  hour: 'numeric',
  minute: '2-digit',
  timeZoneName: 'short',
};

const viewerTimeZone = () => Intl.DateTimeFormat().resolvedOptions().timeZone;

// The browser may not know every time zone the server does
const isKnownTimeZone = (timeZone: string) => {
  try {
    new Intl.DateTimeFormat(undefined, { timeZone });
    return true;
  } catch {
    return false;
  }
};

export const StatusEvent: React.FC<{
  event: ApiEventJSON;
  uri: string;
  url: string | null;
}> = ({ event, uri, url }) => {
  const calendarHref = useMemo(
    () =>
      `data:text/calendar;charset=utf-8,${encodeURIComponent(
        eventToICalendar(event, { uid: uri, url: url ?? uri }),
      )}`,
    [event, uri, url],
  );

  // Show the time where the event takes place, and the reader's own time
  // when it differs
  const eventTimeZone =
    event.time_zone && isKnownTimeZone(event.time_zone)
      ? event.time_zone
      : undefined;
  const showLocalTime = !!eventTimeZone && eventTimeZone !== viewerTimeZone();

  return (
    <div className={classes.event}>
      <strong className={classes.name}>{event.name}</strong>

      <p className={classes.detail}>
        <Icon id='calendar' icon={CalendarBlankIcon} aria-hidden />
        <time dateTime={event.starts_at}>
          <FormattedDate
            value={event.starts_at}
            timeZone={eventTimeZone}
            {...dateFormat}
          />
          {showLocalTime && (
            <>
              {' '}
              <FormattedMessage
                id='status.event.local_time'
                defaultMessage='({time} your time)'
                values={{
                  time: (
                    <FormattedDate
                      value={event.starts_at}
                      weekday='short'
                      hour='numeric'
                      minute='2-digit'
                      timeZoneName='short'
                    />
                  ),
                }}
              />
            </>
          )}
        </time>
      </p>

      {event.location && (
        <p className={classes.detail}>
          <Icon id='map-pin' icon={MapPinIcon} aria-hidden />
          <span>{event.location}</span>
        </p>
      )}

      <a
        className={classes.addToCalendar}
        href={calendarHref}
        download='event.ics'
      >
        <Icon id='calendar-plus' icon={CalendarPlusIcon} aria-hidden />
        <FormattedMessage
          id='status.event.add_to_calendar'
          defaultMessage='Add to calendar'
        />
      </a>
    </div>
  );
};
