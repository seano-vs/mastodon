# frozen_string_literal: true

class REST::EventSerializer < ActiveModel::Serializer
  # Please update `app/javascript/mastodon/api_types/events.ts` when making changes to the attributes

  attributes :name, :starts_at, :ends_at, :time_zone, :location, :online, :cancelled, :participants_count

  attribute :participating, if: :signed_in?

  # We only see every RSVP to our own events
  def participants_count
    object.participants_count if object.local?
  end

  # shortcut: one query per event shown, batch it like favourites if event-heavy timelines get slow
  def participating
    object.participating?(scope.account)
  end

  def signed_in?
    !scope.nil?
  end
end
