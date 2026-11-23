// See app/serializers/rest/event_serializer.rb

export interface ApiEventJSON {
  name: string;
  starts_at: string;
  ends_at: string | null;
  time_zone: string | null;
  // A link to the event when it is online
  location: string | null;
  online: boolean;
  cancelled: boolean;
}
