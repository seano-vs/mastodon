# frozen_string_literal: true

# The organizer of an event declined one of our RSVPs
class ActivityPub::Activity::Ignore < ActivityPub::Activity
  def perform
    EventParticipation.local.to_events_by(@account).find_by(uri: object_uri)&.destroy
  end
end
