# frozen_string_literal: true

# An RSVP to a local event (FEP-8a8e). It is recorded and accepted, or answered
# with an `Ignore` when the event is cancelled
class ActivityPub::Activity::Join < ActivityPub::Activity
  include Payloadable

  def perform
    return if !@json['id'].is_a?(String) || non_matching_uri_hosts?(@account.uri, @json['id']) || @account.inbox_url.blank?

    status = status_from_uri(object_uri)
    return if status.nil? || !status.local? || !status.with_event? || !visible_to_sender?(status)

    json = if status.event.cancelled?
             serialize_payload(status, ActivityPub::IgnoreJoinSerializer, join_uri: @json['id'])
           else
             serialize_payload(participate!(status.event), ActivityPub::AcceptJoinSerializer)
           end

    ActivityPub::DeliveryWorker.perform_async(json.to_json, status.account_id, @account.inbox_url)
  end

  private

  # A repeated `Join` takes over the old one's ID, as the sender will look for
  # it in our `Accept`
  def participate!(event)
    participation = event.participations.find_or_initialize_by(account: @account)
    participation.update!(uri: @json['id'])
    participation
  end

  def visible_to_sender?(status)
    StatusPolicy.new(@account, status).show? && !status.account.blocking?(@account) && !status.account.domain_blocking?(@account.domain)
  end
end
