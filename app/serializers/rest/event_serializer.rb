# frozen_string_literal: true

class REST::EventSerializer < ActiveModel::Serializer
  # Please update `app/javascript/mastodon/api_types/events.ts` when making changes to the attributes

  attributes :name, :starts_at, :ends_at, :time_zone, :location, :online, :cancelled, :participants_count, :joinable

  attribute :participating, if: :current_user?

  # We only see every RSVP to our own events
  def participants_count
    object.participants_count if object.local?
  end

  def joinable
    object.joinable?
  end

  def participating
    object.participating?(current_user.account)
  end

  def current_user?
    !current_user.nil?
  end
end
