# frozen_string_literal: true

class UnparticipateService < BaseService
  include Payloadable

  # Withdraw an RSVP, and tell the event's organizer when it is remote
  # @param [Account] account
  # @param [Status] status
  def call(account, status)
    participation = status.event&.participations&.find_by(account: account)
    return if participation.nil?

    participation.destroy!

    return unless status.account.activitypub?

    json = serialize_payload(participation, ActivityPub::LeaveSerializer).to_json
    ActivityPub::DeliveryWorker.perform_async(json, account.id, status.account.inbox_url)
  end
end
