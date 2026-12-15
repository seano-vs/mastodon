# frozen_string_literal: true

# Withdraws an RSVP to a local event
class ActivityPub::Activity::Leave < ActivityPub::Activity
  def perform
    status = status_from_uri(object_uri)
    return if status.nil? || !status.local? || !status.with_event?

    status.event.participations.find_by(account: @account)&.destroy
  end
end
