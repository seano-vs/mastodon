// See app/serializers/rest/event_serializer.rb

export interface ApiEventJSON {
  name: string;
  starts_at: string;
  ends_at: string | null;
  time_zone: string | null;
  // A link to the event when it is online
  location: string | null;
  online: boolean;
  // Our own events are only scheduled or cancelled
  state: 'scheduled' | 'cancelled' | 'postponed' | 'tentative' | 'unknown';
  // Only known for the server's own events
  participants_count: number | null;
  joinable: boolean;
  // Only present when signed in
  participating?: boolean;
}
