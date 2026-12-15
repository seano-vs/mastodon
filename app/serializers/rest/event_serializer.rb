# frozen_string_literal: true

class REST::EventSerializer < ActiveModel::Serializer
  # Please update `app/javascript/mastodon/api_types/events.ts` when making changes to the attributes

  attributes :name, :starts_at, :ends_at, :time_zone, :location, :online, :cancelled, :participants_count

  attribute :participating, if: :signed_in?

  # We only see every RSVP to our own events
  def participants_count
    object.participants_count if object.local?
  end

  # One query per event, unlike favourites and bookmarks, which
  # StatusRelationshipsPresenter loads for a whole page at once
  def participating
    object.participating?(scope.account)
  end

  def signed_in?
    !scope.nil?
  end
end
