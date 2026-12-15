import { useMemo } from 'react';

import { defineMessages, FormattedMessage, useIntl } from 'react-intl';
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
import { browserTimeZone, knownTimeZone } from '@/mastodon/utils/time_zones';

import { Icon } from '../icon';

import classes from './event.module.scss';

export const eventDateFormat: FormatDateOptions = {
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

const displayUrl = (url: string) => url.replace(/^https?:\/\//, '');

const stateMessages = defineMessages({
  cancelled: { id: 'status.event.cancelled', defaultMessage: 'Cancelled' },
  postponed: { id: 'status.event.postponed', defaultMessage: 'Postponed' },
  tentative: { id: 'status.event.tentative', defaultMessage: 'Tentative' },
  unknown: {
    id: 'status.event.unknown_state',
    defaultMessage: 'Status unknown',
  },
});

// Events whose date no longer holds
export const isInactiveEvent = (event: ApiEventJSON) =>
  event.state === 'cancelled' || event.state === 'postponed';

export const StatusEvent: React.FC<{
  event: ApiEventJSON;
  uri: string;
  url: string | null;
  // Shown as a Going button when given
  onToggleRsvp?: () => void;
  rsvpPending?: boolean;
  // The post's images, shown at the top of the page
  banner?: React.ReactNode;
}> = ({ event, uri, url, onToggleRsvp, rsvpPending, banner }) => {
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
  const eventTimeZone = knownTimeZone(event.time_zone);
  const showLocalTime = !!eventTimeZone && eventTimeZone !== browserTimeZone();

  const formatTime = (options: FormatDateOptions) =>
    event.ends_at
      ? intl.formatDateTimeRange(event.starts_at, event.ends_at, options)
      : intl.formatDate(event.starts_at, options);

  return (
    <div
      className={classNames(
        classes.event,
        isInactiveEvent(event) && classes.inactive,
      )}
    >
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
        <div className={classes.header}>
          <strong className={classes.name}>{event.name}</strong>

          {event.state !== 'scheduled' && (
            <span className={classes.badge}>
              {intl.formatMessage(stateMessages[event.state])}
            </span>
          )}
        </div>

        <p className={classes.detail}>
          <Icon id='calendar' icon={CalendarBlankIcon} aria-hidden />
          <time className={classes.time} dateTime={event.starts_at}>
            {formatTime({ ...eventDateFormat, timeZone: eventTimeZone })}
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
              disabled={rsvpPending}
              onClick={onToggleRsvp}
            >
              <Icon id='calendar-check' icon={CalendarCheckIcon} aria-hidden />
              <FormattedMessage
                id='status.event.going'
                defaultMessage='Going'
              />
            </button>
          )}

          {!isInactiveEvent(event) && (
            <a
              className={classes.addToCalendar}
              href={calendarHref}
              download={`${event.name}.ics`}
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

      <svg className={classes.fold} viewBox='0 0 24 24' aria-hidden>
        <path d='M23 1H8a7 7 0 0 0-7 7v15z' />
      </svg>
    </div>
  );
};
