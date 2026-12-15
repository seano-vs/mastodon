import type { ApiEventJSON } from '@/mastodon/api_types/events';
import { fireEvent, render, screen } from '@/testing/rendering';

import { StatusEvent } from './event';

const event: ApiEventJSON = {
  name: 'Central Park cleanup',
  starts_at: '2026-12-05T15:30:00.000Z',
  ends_at: null,
  time_zone: 'America/New_York',
  location: 'Bethesda Terrace, Central Park',
  online: false,
  state: 'scheduled',
  participants_count: null,
  joinable: true,
};

const renderEvent = (
  overrides: Partial<ApiEventJSON> = {},
  onToggleRsvp?: () => void,
) =>
  render(
    <StatusEvent
      event={{ ...event, ...overrides }}
      uri='https://example.com/users/alice/statuses/1'
      url='https://example.com/@alice/1'
      onToggleRsvp={onToggleRsvp}
    />,
  );

describe('<StatusEvent />', () => {
  afterEach(() => {
    vi.restoreAllMocks();
  });

  it('shows the title and location', () => {
    renderEvent();

    expect(screen.getByText('Central Park cleanup')).toBeTruthy();
    expect(screen.getByText('Bethesda Terrace, Central Park')).toBeTruthy();
  });

  it("shows the start time in the event's time zone", () => {
    renderEvent();

    expect(screen.getByRole('time').textContent).toMatch(/10:30\s?AM EST/);
  });

  it("adds the reader's own time when it differs", () => {
    vi.spyOn(Intl.DateTimeFormat.prototype, 'resolvedOptions').mockReturnValue({
      ...new Intl.DateTimeFormat().resolvedOptions(),
      timeZone: 'Europe/London',
    });

    renderEvent();

    expect(screen.getByRole('time').textContent).toMatch(/your time/);
  });

  it("falls back to the reader's time zone when the event has none", () => {
    renderEvent({ time_zone: null });

    const localTime = new Intl.DateTimeFormat('en', {
      hour: 'numeric',
      minute: '2-digit',
    }).format(new Date(event.starts_at));

    expect(screen.getByRole('time').textContent).toContain(localTime);
    expect(screen.getByRole('time').textContent).not.toMatch(/your time/);
  });

  it('offers a calendar file, named after the event', () => {
    renderEvent();

    const link = screen.getByRole('link', { name: 'Add to calendar' });
    expect(link.getAttribute('download')).toBe(`${event.name}.ics`);
    expect(link).toHaveProperty(
      'href',
      expect.stringMatching(/^data:text\/calendar/),
    );
  });

  it('shows a time range when there is an end time', () => {
    renderEvent({ ends_at: '2026-12-05T18:30:00.000Z' });

    expect(screen.getByRole('time').textContent).toMatch(
      /10:30\s?AM\s?–\s?1:30\s?PM EST/,
    );
  });

  it('links to online events', () => {
    renderEvent({
      online: true,
      location: 'https://meet.example.com/nyc-parks',
    });

    expect(
      screen.getByRole('link', { name: 'meet.example.com/nyc-parks' }),
    ).toHaveProperty('href', 'https://meet.example.com/nyc-parks');
  });

  it('marks online events without a link as online', () => {
    renderEvent({ online: true, location: null });

    expect(screen.getByText('Online')).toBeTruthy();
  });

  it('marks cancelled events, without offering a calendar file', () => {
    renderEvent({ state: 'cancelled' });

    expect(screen.getByText('Cancelled')).toBeTruthy();
    expect(screen.queryByRole('link', { name: 'Add to calendar' })).toBeNull();
  });

  it('marks postponed events, without offering a calendar file', () => {
    renderEvent({ state: 'postponed' });

    expect(screen.getByText('Postponed')).toBeTruthy();
    expect(screen.queryByRole('link', { name: 'Add to calendar' })).toBeNull();
  });

  it('marks tentative events', () => {
    renderEvent({ state: 'tentative' });

    expect(screen.getByText('Tentative')).toBeTruthy();
  });

  it('marks events with an unknown status', () => {
    renderEvent({ state: 'unknown' });

    expect(screen.getByText('Status unknown')).toBeTruthy();
  });

  it('offers an RSVP button that shows when the reader is going', () => {
    const onToggleRsvp = vi.fn();
    const { rerender } = renderEvent({ participating: false }, onToggleRsvp);

    const button = screen.getByRole('button', { name: 'Going' });
    expect(button.getAttribute('aria-pressed')).toBe('false');

    fireEvent.click(button);
    expect(onToggleRsvp).toHaveBeenCalledOnce();

    rerender(
      <StatusEvent
        event={{ ...event, participating: true }}
        uri='https://example.com/users/alice/statuses/1'
        url='https://example.com/@alice/1'
        onToggleRsvp={onToggleRsvp}
      />,
    );
    expect(
      screen
        .getByRole('button', { name: 'Going' })
        .getAttribute('aria-pressed'),
    ).toBe('true');
  });

  it('disables the RSVP button while a change is being saved', () => {
    render(
      <StatusEvent
        event={event}
        uri='https://example.com/users/alice/statuses/1'
        url='https://example.com/@alice/1'
        onToggleRsvp={vi.fn()}
        rsvpPending
      />,
    );

    expect(
      screen.getByRole('button', { name: 'Going' }).hasAttribute('disabled'),
    ).toBe(true);
  });

  it('shows how many people are going', () => {
    renderEvent({ participants_count: 3 });

    expect(screen.getByText('3 going')).toBeTruthy();
    expect(screen.queryByRole('button')).toBeNull();
  });

  it("shows the post's images at the top of the card", () => {
    render(
      <StatusEvent
        event={event}
        uri='https://example.com/users/alice/statuses/1'
        url='https://example.com/@alice/1'
        banner={<img alt='Park map' src='https://example.com/map.png' />}
      />,
    );

    expect(
      screen
        .getByRole('img', { name: 'Park map' })
        .compareDocumentPosition(screen.getByText('Central Park cleanup')),
    ).toBe(Node.DOCUMENT_POSITION_FOLLOWING);
  });
});
