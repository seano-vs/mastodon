import { useEffect, useMemo, useState } from 'react';

import { FormattedMessage, useIntl } from 'react-intl';
import type { FormatDateOptions } from 'react-intl';

import classNames from 'classnames';

import {
  CalendarBlankIcon,
  CalendarPlusIcon,
  GlobeIcon,
  MapPinIcon,
} from '@phosphor-icons/react';

import type { ApiEventJSON } from '@/mastodon/api_types/events';
import { reduceMotion } from '@/mastodon/initial_state';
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

// Leaves torn off before landing on the event's day, like a flip calendar
const FLIP_LEAVES = 3;
const DAY_MS = 24 * 60 * 60 * 1000;

// shortcut: remembered per page load only, so a reload flips again
const flippedEvents = new Set<string>();

const motionAllowed = () =>
  !reduceMotion &&
  typeof IntersectionObserver !== 'undefined' &&
  !window.matchMedia('(prefers-reduced-motion: reduce)').matches;

/**
 * Covers the card with calendar leaves the first time it scrolls into view,
 * then flips them away. Returns whether the leaves are still showing.
 */
const useFlipOnFirstView = (uri: string) => {
  const [element, setElement] = useState<HTMLDivElement | null>(null);
  const [state, setState] = useState<'idle' | 'flipping' | 'done'>(() =>
    flippedEvents.has(uri) || !motionAllowed() ? 'done' : 'idle',
  );

  useEffect(() => {
    if (state !== 'idle' || !element) return;

    const observer = new IntersectionObserver(
      ([entry]) => {
        if (!entry?.isIntersecting) return;

        flippedEvents.add(uri);
        setState('flipping');
        observer.disconnect();
      },
      { threshold: 0.6 },
    );

    observer.observe(element);
    return () => {
      observer.disconnect();
    };
  }, [element, state, uri]);

  return {
    observe: setElement,
    showLeaves: state !== 'done',
    flipping: state === 'flipping',
    finish: () => {
      setState('done');
    },
  };
};

// Shows links to online events without their protocol, e.g. meet.example.com/abc
const displayUrl = (url: string) => url.replace(/^https?:\/\//, '');

export const StatusEvent: React.FC<{
  event: ApiEventJSON;
  uri: string;
  url: string | null;
}> = ({ event, uri, url }) => {
  const intl = useIntl();
  const { observe, showLeaves, flipping, finish } = useFlipOnFirstView(uri);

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
      {/* Drawn like the calendar icon: ring tabs over a hollow header,
          then the date as a small copy of the icon. Decorative, as the full
          date is in the <time> below. */}
      <div className={classes.bar} aria-hidden />

      <div className={classes.page} ref={observe}>
        {showLeaves &&
          // The earliest day is on top and flips first
          Array.from({ length: FLIP_LEAVES }, (_, i) => {
            const day = new Date(
              Date.parse(event.starts_at) - (FLIP_LEAVES - i) * DAY_MS,
            );

            return (
              <div
                key={i}
                className={classNames(
                  classes.leaf,
                  flipping && classes.flipping,
                )}
                style={{
                  zIndex: FLIP_LEAVES - i,
                  animationDelay: `${i * 220}ms`,
                }}
                onAnimationEnd={i === FLIP_LEAVES - 1 ? finish : undefined}
                aria-hidden
              >
                <span className={classes.leafMonth}>
                  {intl.formatDate(day, {
                    month: 'long',
                    timeZone: eventTimeZone,
                  })}
                </span>
                <span className={classes.leafDay}>
                  {intl.formatDate(day, {
                    day: 'numeric',
                    timeZone: eventTimeZone,
                  })}
                </span>
              </div>
            );
          })}

        <div className={classes.date} aria-hidden>
          <span className={classes.month}>
            {intl.formatDate(event.starts_at, {
              month: 'short',
              timeZone: eventTimeZone,
            })}
          </span>
          <span className={classes.day}>
            {intl.formatDate(event.starts_at, {
              day: 'numeric',
              timeZone: eventTimeZone,
            })}
          </span>
        </div>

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
        </div>
      </div>
    </div>
  );
};
