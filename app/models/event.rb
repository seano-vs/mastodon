# frozen_string_literal: true

# == Schema Information
#
# Table name: events
#
#  id                 :bigint(8)        not null, primary key
#  cancelled          :boolean          default(FALSE), not null
#  ends_at            :datetime
#  location           :string
#  name               :string           not null
#  online             :boolean          default(FALSE), not null
#  participants_count :integer          default(0), not null
#  starts_at          :datetime         not null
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
  validate :validate_starts_at_range
  validate :validate_no_poll, if: :local?

  after_commit :reset_parent_cache

  delegate :local?, to: :status

  def participating?(account)
    participations.exists?(account: account)
  end

  def reset_parent_cache
    Rails.cache.delete("v3:statuses/#{status_id}")
  end

  private

  def validate_starts_at_range
    errors.add(:starts_at, :invalid) if starts_at.present? && !(1..9999).cover?(starts_at.year)
  end

  def validate_no_poll
    errors.add(:base, I18n.t('events.errors.poll_conflict')) if status.poll.present?
  end
end
