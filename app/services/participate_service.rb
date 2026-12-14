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
    raise Mastodon::ValidationError, I18n.t('events.errors.not_joinable') if event.nil? || event.cancelled?

    participation = event.participations.find_by(account: account)
    return participation if participation.present?

    participation = event.participations.create!(account: account)

    if status.account.activitypub?
      json = serialize_payload(participation, ActivityPub::JoinSerializer).to_json
      ActivityPub::DeliveryWorker.perform_async(json, account.id, status.account.inbox_url)
    end

    participation
  end
end
