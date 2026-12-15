# frozen_string_literal: true

class UnparticipateService < BaseService
  include Payloadable

  # Withdraw an RSVP, and tell the event's organizer when it is remote
  # @param [Account] account
  # @param [Status] status
  def call(account, status)
    return unless status.with_event?

    participation = status.event.participations.find_by(account: account)
    return if participation.nil?

    participation.destroy!
    deliver(participation, status.account)
  end

  private

  def deliver(participation, organizer)
    return unless organizer.activitypub? && organizer.inbox_url.present?

    json = serialize_payload(participation, ActivityPub::LeaveSerializer).to_json
    ActivityPub::DeliveryWorker.perform_async(json, participation.account_id, organizer.inbox_url)
  end
end
