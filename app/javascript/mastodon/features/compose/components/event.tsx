import type React from 'react';
import { useCallback, useMemo } from 'react';

import { defineMessages, FormattedMessage, useIntl } from 'react-intl';

import { PlusIcon } from '@phosphor-icons/react';

import {
  changeComposeEvent,
  removeComposeEvent,
} from '@/mastodon/actions/compose_typed';
import { Button } from '@/mastodon/components/button';
import {
  SelectField,
  TextInputField,
  ToggleField,
} from '@/mastodon/components/form_fields';
import { useAppDispatch, useAppSelector } from '@/mastodon/store';
import { selectableTimeZones } from '@/mastodon/utils/time_zones';

import { defaultEndInputs, hasEndTime } from '../util/event';
import type { ComposeEvent } from '../util/event';

import classes from './attachments.module.scss';
import { selectComposeEvent, selectComposeEventLimits } from './selectors';

const messages = defineMessages({
  namePlaceholder: {
    id: 'compose.event.name_placeholder',
    defaultMessage: 'Event title',
  },
  locationPlaceholder: {
    id: 'compose.event.location_placeholder',
    defaultMessage: 'Where is it happening?',
  },
  linkPlaceholder: {
    id: 'compose.event.link_placeholder',
    defaultMessage: 'https://',
  },
});

export const ComposeEventForm: React.FC = () => {
  const event = useAppSelector(selectComposeEvent);
  const isEditing = useAppSelector((state) => !!state.compose.get('id'));
  const { maxNameLength, maxLocationLength } = useAppSelector(
    selectComposeEventLimits,
  );
  const intl = useIntl();
  const dispatch = useAppDispatch();

  const handleChange: React.ChangeEventHandler<HTMLInputElement> = useCallback(
    ({ target }) => {
      dispatch(
        changeComposeEvent({
          [target.name as keyof ComposeEvent]: target.value,
        }),
      );
    },
    [dispatch],
  );

  const handleTimeZoneChange: React.ChangeEventHandler<HTMLSelectElement> =
    useCallback(
      ({ target }) => {
        dispatch(changeComposeEvent({ time_zone: target.value }));
      },
      [dispatch],
    );

  const timeZones = useMemo(
    () => (event ? selectableTimeZones(event.time_zone) : []),
    [event],
  );

  // The location field holds a place or a link, so switching clears it
  const handleOnlineChange: React.ChangeEventHandler<HTMLInputElement> =
    useCallback(
      ({ target }) => {
        dispatch(changeComposeEvent({ online: target.checked, location: '' }));
      },
      [dispatch],
    );

  const handleCancelledChange: React.ChangeEventHandler<HTMLInputElement> =
    useCallback(
      ({ target }) => {
        dispatch(changeComposeEvent({ cancelled: target.checked }));
      },
      [dispatch],
    );

  const handleAddEnd = useCallback(() => {
    if (event) {
      dispatch(changeComposeEvent(defaultEndInputs(event)));
    }
  }, [dispatch, event]);

  const handleRemoveEnd = useCallback(() => {
    dispatch(changeComposeEvent({ end_date: '', end_time: '' }));
  }, [dispatch]);

  const handleDelete = useCallback(() => {
    dispatch(removeComposeEvent());
  }, [dispatch]);

  if (!event) {
    return null;
  }

  return (
    <div className={classes.event}>
      <TextInputField
        name='name'
        label={
          <FormattedMessage id='compose.event.name' defaultMessage='Title' />
        }
        placeholder={intl.formatMessage(messages.namePlaceholder)}
        value={event.name}
        onChange={handleChange}
        maxLength={maxNameLength}
        autoComplete='off'
        autoFocus
        compact
        required
      />

      <div className={classes.eventWhen}>
        <TextInputField
          type='date'
          name='date'
          label={
            <FormattedMessage id='compose.event.date' defaultMessage='Date' />
          }
          value={event.date}
          onChange={handleChange}
          compact
          required
        />

        <TextInputField
          type='time'
          name='time'
          label={
            <FormattedMessage
              id='compose.event.start_time'
              defaultMessage='Start time'
            />
          }
          value={event.time}
          onChange={handleChange}
          compact
          required
        />
      </div>

      <SelectField
        label={
          <FormattedMessage
            id='compose.event.time_zone'
            defaultMessage='Time zone'
          />
        }
        value={event.time_zone}
        onChange={handleTimeZoneChange}
        required
      >
        {timeZones.map((timeZone) => (
          <option key={timeZone} value={timeZone}>
            {timeZone.replaceAll('_', ' ')}
          </option>
        ))}
      </SelectField>

      {hasEndTime(event) ? (
        <div className={classes.eventWhen}>
          <TextInputField
            type='date'
            name='end_date'
            label={
              <FormattedMessage
                id='compose.event.end_date'
                defaultMessage='End date'
              />
            }
            value={event.end_date}
            min={event.date}
            onChange={handleChange}
            compact
            required
          />

          <TextInputField
            type='time'
            name='end_time'
            label={
              <FormattedMessage
                id='compose.event.end_time'
                defaultMessage='End time'
              />
            }
            value={event.end_time}
            onChange={handleChange}
            compact
            required
          />

          <Button
            variant='ghost'
            size='xs'
            className={classes.eventRemoveEnd}
            onClick={handleRemoveEnd}
          >
            <FormattedMessage
              id='compose.event.remove_end'
              defaultMessage='Remove end time'
            />
          </Button>
        </div>
      ) : (
        <Button
          variant='ghost'
          size='xs'
          leadingIcon={PlusIcon}
          className={classes.eventAddEnd}
          onClick={handleAddEnd}
        >
          <FormattedMessage
            id='compose.event.add_end'
            defaultMessage='Add end time'
          />
        </Button>
      )}

      <ToggleField
        checked={event.online}
        size='sm'
        onChange={handleOnlineChange}
        label={
          <FormattedMessage
            id='compose.event.online'
            defaultMessage='Online event'
          />
        }
      />

      {event.online ? (
        <TextInputField
          type='url'
          name='location'
          label={
            <FormattedMessage id='compose.event.link' defaultMessage='Link' />
          }
          placeholder={intl.formatMessage(messages.linkPlaceholder)}
          value={event.location}
          onChange={handleChange}
          maxLength={maxLocationLength}
          compact
          required={false}
        />
      ) : (
        <TextInputField
          name='location'
          label={
            <FormattedMessage
              id='compose.event.location'
              defaultMessage='Location'
            />
          }
          placeholder={intl.formatMessage(messages.locationPlaceholder)}
          value={event.location}
          onChange={handleChange}
          maxLength={maxLocationLength}
          compact
          required={false}
        />
      )}

      {isEditing && (
        <ToggleField
          checked={event.cancelled}
          size='sm'
          onChange={handleCancelledChange}
          label={
            <FormattedMessage
              id='compose.event.cancelled'
              defaultMessage='Cancelled'
            />
          }
          hint={
            <FormattedMessage
              id='compose.event.cancelled_hint'
              defaultMessage='Shows that this event will no longer take place, without deleting the post'
            />
          }
        />
      )}

      <Button
        variant='ghost'
        color='destructive'
        size='xs'
        className={classes.eventDelete}
        onClick={handleDelete}
      >
        <FormattedMessage
          id='compose.event.delete'
          defaultMessage='Remove event'
        />
      </Button>
    </div>
  );
};
