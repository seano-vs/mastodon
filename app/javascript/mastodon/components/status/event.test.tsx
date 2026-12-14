import type { ApiEventJSON } from '@/mastodon/api_types/events';
import { act, fireEvent, render, screen } from '@/testing/rendering';

import { StatusEvent } from './event';

const event: ApiEventJSON = {
  name: 'Central Park cleanup',
  starts_at: '2026-12-05T15:30:00.000Z',
  ends_at: null,
  time_zone: 'America/New_York',
  location: 'Bethesda Terrace, Central Park',
  online: false,
  cancelled: false,
};

const renderEvent = (overrides: Partial<ApiEventJSON> = {}) =>
  render(
    <StatusEvent
      event={{ ...event, ...overrides }}
      uri='https://example.com/users/alice/statuses/1'
      url='https://example.com/@alice/1'
    />,
  );

describe('<StatusEvent />', () => {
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
    vi.restoreAllMocks();
  });

  it("falls back to the reader's time zone when the event has none", () => {
    renderEvent({ time_zone: null });

    expect(screen.getByRole('time').textContent).not.toMatch(/your time/);
  });

  it('offers a calendar file', () => {
    renderEvent();

    expect(
      screen.getByRole('link', { name: 'Add to calendar' }),
    ).toHaveProperty('href', expect.stringMatching(/^data:text\/calendar/));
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
    renderEvent({ cancelled: true });

    expect(screen.getByText('Cancelled')).toBeTruthy();
    expect(screen.queryByRole('link', { name: 'Add to calendar' })).toBeNull();
  });

  describe('flip animation', () => {
    let intersect: () => void;

    beforeEach(() => {
      vi.stubGlobal(
        'IntersectionObserver',
        class {
          constructor(callback: IntersectionObserverCallback) {
            intersect = () => {
              callback(
                [{ isIntersecting: true } as IntersectionObserverEntry],
                this as unknown as IntersectionObserver,
              );
            };
          }
          observe = vi.fn();
          disconnect = vi.fn();
        },
      );
      vi.stubGlobal('matchMedia', () => ({ matches: false }));
    });

    afterEach(() => {
      vi.unstubAllGlobals();
    });

    it('flips leaves for the days before the event once, when it comes into view', () => {
      const props = {
        event,
        uri: 'https://example.com/users/alice/statuses/flip',
        url: null,
      };
      const { unmount } = render(<StatusEvent {...props} />);

      // Dec 2, 3 and 4 cover the card until it is seen
      const leaves = screen.getAllByText('December');
      expect(leaves).toHaveLength(3);

      act(() => {
        intersect();
      });
      // jsdom has no AnimationEvent, so React listens for the prefixed name
      const lastLeaf = leaves.at(-1)?.parentElement;
      if (!lastLeaf) throw new Error('missing leaf');
      fireEvent(lastLeaf, new Event('webkitAnimationEnd', { bubbles: true }));

      expect(screen.queryAllByText('December')).toHaveLength(0);

      // Seen once, so it does not flip again when shown anew
      unmount();
      render(<StatusEvent {...props} />);
      expect(screen.queryAllByText('December')).toHaveLength(0);
    });
  });
});
