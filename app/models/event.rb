# frozen_string_literal: true

# == Schema Information
#
# Table name: events
#
#  id                 :bigint(8)        not null, primary key
#  ends_at            :datetime
#  join_mode          :string
#  location           :string
#  name               :string           not null
#  online             :boolean          default(FALSE), not null
#  participants_count :integer          default(0), not null
#  starts_at          :datetime         not null
#  state              :integer          default("scheduled"), not null
#  time_zone          :string
#  created_at         :datetime         not null
#  updated_at         :datetime         not null
#  status_id          :bigint(8)        not null
#

class Event < ApplicationRecord
  NAME_LENGTH_LOCAL_LIMIT = 100
  NAME_LENGTH_HARD_LIMIT = 256
  LOCATION_LENGTH_LOCAL_LIMIT = 200
  LOCATION_LENGTH_HARD_LIMIT = 2048

  belongs_to :status, inverse_of: :event

  # The statuses of FEP-8a8e, of which our own events are only scheduled or
  # cancelled. Rescheduled events and events moved online are scheduled
  enum :state, { scheduled: 0, cancelled: 1, postponed: 2, tentative: 3, unknown: 4 }, validate: true
  has_many :participations, class_name: 'EventParticipation', inverse_of: :event, dependent: nil

  normalizes :name, :location, with: ->(value) { value.squish.presence }
  # Store the canonical IANA identifier even if given a Rails time zone name
  normalizes :time_zone, with: ->(time_zone) { ActiveSupport::TimeZone[time_zone]&.tzinfo&.identifier }

  validates :name, :starts_at, presence: true
  validates :name, length: { maximum: NAME_LENGTH_LOCAL_LIMIT }, if: :local?
  validates :name, length: { maximum: NAME_LENGTH_HARD_LIMIT }, unless: :local?
  validates :location, length: { maximum: LOCATION_LENGTH_LOCAL_LIMIT }, if: :local?
  validates :location, length: { maximum: LOCATION_LENGTH_HARD_LIMIT }, unless: :local?
  validates :ends_at, comparison: { greater_than: :starts_at }, allow_nil: true, if: :starts_at
  validates :location, url: true, if: -> { online? && location.present? }
  validates :state, inclusion: { in: %w(scheduled cancelled) }, if: :local?
  validate :validate_years

  after_commit :reset_parent_cache

  delegate :local?, to: :status, allow_nil: true

  # We only send RSVPs that are accepted without approval, as we have no way
  # to show one waiting for it
  def joinable?
    !cancelled? && !end_time.past? && (local? || join_mode == 'free')
  end

  # Open-ended events are taken to end with the day they start on
  def end_time
    ends_at || starts_at.in_time_zone(time_zone || 'UTC').end_of_day
  end

  def participating?(account)
    participations.exists?(account: account)
  end

  def snapshot
    slice(:name, :starts_at, :ends_at, :time_zone, :location, :online, :state)
  end

  def reset_parent_cache
    Rails.cache.delete_multi(["v3:statuses/#{status_id}", "statuses/show:v3:statuses/#{status_id}", "fan-out/#{status_id}"])
  end

  private

  # Years that iCalendar and ISO 8601 can represent
  def validate_years
    %i(starts_at ends_at).each do |attribute|
      value = public_send(attribute)
      errors.add(attribute, :invalid) if value.present? && !(1..9999).cover?(value.year)
    end
  end
end
