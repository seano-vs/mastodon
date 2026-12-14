# frozen_string_literal: true

# == Schema Information
#
# Table name: event_participations
#
#  id         :bigint(8)        not null, primary key
#  uri        :string
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  account_id :bigint(8)        not null
#  event_id   :bigint(8)        not null
#

# An RSVP: `account` is going to `event`. `uri` is the ID of the `Join`
# activity, ours for local accounts and the sender's for remote ones
class EventParticipation < ApplicationRecord
  belongs_to :event, inverse_of: :participations, counter_cache: :participants_count
  belongs_to :account

  validates :account_id, uniqueness: { scope: :event_id }

  before_validation :generate_uri, if: -> { uri.blank? && account&.local? }

  # The counter cache skips callbacks, so the cached status would go stale
  after_commit { event.reset_parent_cache }

  private

  def generate_uri
    self.uri = ActivityPub::TagManager.instance.generate_uri_for(self).to_s
  end
end
