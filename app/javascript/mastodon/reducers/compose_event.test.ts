import { configureStore } from '@reduxjs/toolkit';
import { fromJS } from 'immutable';

import {
  COMPOSE_POLL_ADD,
  COMPOSE_SET_STATUS,
  COMPOSE_UNMOUNT,
} from '@/mastodon/actions/compose';
import {
  addComposeEvent,
  changeComposeEvent,
} from '@/mastodon/actions/compose_typed';
import { defaultMiddleware } from '@/mastodon/store/store';

import { composeReducer } from './compose';
import { rootReducer } from './index';
import { selectComposerIsChanged, submitComposer } from './slices/composer';

const initialState = composeReducer(undefined, { type: '@@INIT' });

const statusToEdit = (overrides = {}) =>
  fromJS({
    id: '1',
    in_reply_to_id: null,
    visibility: 'public',
    media_attachments: [],
    sensitive: false,
    language: 'en',
    quote: null,
    quote_approval: null,
    poll: null,
    event: null,
    ...overrides,
  });

describe('compose reducer with events', () => {
  it('does not combine a poll and an event', () => {
    const withEvent = composeReducer(initialState, addComposeEvent());
    expect(
      composeReducer(withEvent, { type: COMPOSE_POLL_ADD }).get('poll'),
    ).toBeNull();

    const withPoll = composeReducer(initialState, { type: COMPOSE_POLL_ADD });
    expect(composeReducer(withPoll, addComposeEvent()).get('event')).toBeNull();
  });

  it('ignores changes when there is no event', () => {
    const state = composeReducer(
      initialState,
      changeComposeEvent({ name: 'Central Park cleanup' }),
    );

    expect(state.get('event')).toBeNull();
  });

  it('drops a draft event when editing a post without one', () => {
    const withDraft = composeReducer(initialState, addComposeEvent());
    const state = composeReducer(withDraft, {
      type: COMPOSE_SET_STATUS,
      status: statusToEdit(),
      text: 'Hello',
      spoiler_text: '',
      maxOptions: 4,
    });

    expect(state.get('event')).toBeNull();
    expect(state.get('poll')).toBeNull();
  });

  it('loads the event of the post being edited', () => {
    const state = composeReducer(initialState, {
      type: COMPOSE_SET_STATUS,
      status: statusToEdit({
        event: {
          name: 'Central Park cleanup',
          starts_at: '2026-12-05T15:30:00.000Z',
          ends_at: null,
          time_zone: 'America/New_York',
          location: null,
          online: false,
          state: 'scheduled',
        },
      }),
      text: '',
      spoiler_text: '',
      maxOptions: 4,
    });

    expect(state.get('event')).toEqual({
      name: 'Central Park cleanup',
      location: '',
      online: false,
      cancelled: false,
      time_zone: 'America/New_York',
      date: '2026-12-05',
      time: '10:30',
      end_date: '',
      end_time: '',
    });
  });

  it('keeps a draft with only an event when leaving the composer', () => {
    const mounted = initialState.set('mounted', 1).set('is_composing', true);
    const state = composeReducer(composeReducer(mounted, addComposeEvent()), {
      type: COMPOSE_UNMOUNT,
    });

    expect(state.get('should_redirect_to_compose_page')).toBe(true);
  });
});

describe('composer with events', () => {
  const createStore = () =>
    configureStore({
      reducer: rootReducer,
      middleware: (getDefaultMiddleware) =>
        getDefaultMiddleware(defaultMiddleware),
    });

  let store: ReturnType<typeof createStore>;

  beforeEach(() => {
    store = createStore();
  });

  it('counts an event as an unsaved change', () => {
    expect(selectComposerIsChanged(store.getState())).toBe(false);

    store.dispatch(addComposeEvent());

    expect(selectComposerIsChanged(store.getState())).toBe(true);
  });

  it('treats a post without text or an event as blank', () => {
    store.dispatch(submitComposer());

    expect(store.getState().composer.publishErrors).toContain('empty');
  });

  it('does not treat a post with only an event as blank', () => {
    store.dispatch(addComposeEvent());
    store.dispatch(submitComposer());

    expect(store.getState().composer.publishErrors).not.toContain('empty');
  });

  it('shows an incomplete event until it is changed', () => {
    store.dispatch(addComposeEvent());
    store.dispatch(submitComposer());

    expect(store.getState().composer.publishErrors).toEqual([
      'event-incomplete',
    ]);

    store.dispatch(changeComposeEvent({ name: 'Central Park cleanup' }));

    expect(store.getState().composer.publishErrors).toEqual([]);
  });
});
