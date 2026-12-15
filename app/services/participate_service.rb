# frozen_string_literal: true

class ParticipateService < BaseService
  include Authorization
  include Payloadable

  # RSVP to an event, and tell its organizer when it is remote
  # @param [Account] account
  # @param [Status] status
  # @return [EventParticipation]
  def call(account, status)
    authorize_with account, status, :favourite?

    event = status.event
    raise Mastodon::ValidationError, I18n.t('events.errors.not_joinable') unless event&.joinable?

    participation = event.participations.find_by(account: account) || event.participations.create_or_find_by!(account: account)
    deliver(participation, status.account) if participation.previously_new_record?

    participation
  end

  private

  def deliver(participation, organizer)
    return unless organizer.activitypub? && organizer.inbox_url.present?

    json = serialize_payload(participation, ActivityPub::JoinSerializer).to_json
    ActivityPub::DeliveryWorker.perform_async(json, participation.account_id, organizer.inbox_url)
  end
end
