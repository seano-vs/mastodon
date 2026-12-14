import { useMemo } from 'react';

import { FormattedMessage, useIntl } from 'react-intl';
import type { FormatDateOptions } from 'react-intl';

import classNames from 'classnames';

import {
  CalendarBlankIcon,
  CalendarCheckIcon,
  CalendarPlusIcon,
  GlobeIcon,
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

const localDateFormat: FormatDateOptions = {
  weekday: 'short',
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

// Shows links to online events without their protocol, e.g. meet.example.com/abc
const displayUrl = (url: string) => url.replace(/^https?:\/\//, '');

export const StatusEvent: React.FC<{
  event: ApiEventJSON;
  uri: string;
  url: string | null;
  // Shown as a Going button when given
  onToggleRsvp?: () => void;
  // The post's images, shown at the top of the page
  banner?: React.ReactNode;
}> = ({ event, uri, url, onToggleRsvp, banner }) => {
  const intl = useIntl();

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

  const formatTime = (options: FormatDateOptions) =>
    event.ends_at
      ? intl.formatDateTimeRange(event.starts_at, event.ends_at, options)
      : intl.formatDate(event.starts_at, options);

  return (
    <div
      className={classNames(
        classes.event,
        event.cancelled && classes.cancelled,
      )}
    >
      {/* Drawn like a desk calendar: rings hooked through a tinted header */}
      <div className={classes.bar} aria-hidden>
        {[25, 50, 75].map((at) => (
          <svg
            key={at}
            className={classes.ring}
            style={{ insetInlineStart: `${at}%` }}
            viewBox='0 0 16 30'
          >
            {/* Back leg ends at the card's top edge; front leg curls inside */}
            <path d='M12 11V6a4 4 0 0 0-8 0v11a3.5 3.5 0 0 0 7 0' />
          </svg>
        ))}
      </div>

      {banner && <div className={classes.banner}>{banner}</div>}

      <div className={classes.page}>
        <div className={classes.content}>
          <div className={classes.header}>
            <strong className={classes.name}>{event.name}</strong>

            {event.cancelled && (
              <span className={classes.badge}>
                <FormattedMessage
                  id='status.event.cancelled'
                  defaultMessage='Cancelled'
                />
              </span>
            )}
          </div>

          <p className={classes.detail}>
            <Icon id='calendar' icon={CalendarBlankIcon} aria-hidden />
            <time className={classes.time} dateTime={event.starts_at}>
              {formatTime({ ...dateFormat, timeZone: eventTimeZone })}
              {showLocalTime && (
                <>
                  {' '}
                  <FormattedMessage
                    id='status.event.local_time'
                    defaultMessage='({time} your time)'
                    values={{ time: formatTime(localDateFormat) }}
                  />
                </>
              )}
            </time>
          </p>

          {event.online ? (
            <p className={classes.detail}>
              <Icon id='globe' icon={GlobeIcon} aria-hidden />
              {event.location ? (
                <a
                  href={event.location}
                  target='_blank'
                  rel='noopener nofollow noreferrer'
                >
                  {displayUrl(event.location)}
                </a>
              ) : (
                <FormattedMessage
                  id='status.event.online'
                  defaultMessage='Online'
                />
              )}
            </p>
          ) : (
            event.location && (
              <p className={classes.detail}>
                <Icon id='map-pin' icon={MapPinIcon} aria-hidden />
                <span>{event.location}</span>
              </p>
            )
          )}

          <div className={classes.actions}>
            {onToggleRsvp && (
              <button
                type='button'
                className={classNames(
                  classes.rsvp,
                  event.participating && classes.going,
                )}
                aria-pressed={!!event.participating}
                onClick={onToggleRsvp}
              >
                <Icon
                  id='calendar-check'
                  icon={CalendarCheckIcon}
                  aria-hidden
                />
                {event.participating ? (
                  <FormattedMessage
                    id='status.event.going'
                    defaultMessage='Going'
                  />
                ) : (
                  <FormattedMessage
                    id='status.event.rsvp'
                    defaultMessage="I'm going"
                  />
                )}
              </button>
            )}

            {!event.cancelled && (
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
            )}

            {!!event.participants_count && (
              <span className={classes.count}>
                <FormattedMessage
                  id='status.event.participants'
                  defaultMessage='{count, plural, one {# going} other {# going}}'
                  values={{ count: event.participants_count }}
                />
              </span>
            )}
          </div>
        </div>
      </div>

      <svg className={classes.fold} viewBox='0 0 24 24' aria-hidden>
        <path d='M23 1H8a7 7 0 0 0-7 7v15z' />
      </svg>
    </div>
  );
};
