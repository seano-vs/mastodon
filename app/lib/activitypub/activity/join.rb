# frozen_string_literal: true

# An RSVP to a local event (FEP-8a8e). It is recorded and accepted, or answered
# with an `Ignore` when the event takes no RSVPs
class ActivityPub::Activity::Join < ActivityPub::Activity
  include Payloadable

  def perform
    return if !@json['id'].is_a?(String) || non_matching_uri_hosts?(@account.uri, @json['id']) || @account.inbox_url.blank? || delete_arrived_first?(@json['id'])

    status = status_from_uri(object_uri)
    return if status.nil? || !status.local? || !status.with_event? || !StatusPolicy.new(@account, status).favourite?

    json = if status.event.joinable?
             serialize_payload(participate!(status.event), ActivityPub::AcceptJoinSerializer)
           else
             serialize_payload(EventParticipation.new(event: status.event, account: @account, uri: @json['id']), ActivityPub::IgnoreJoinSerializer)
           end

    ActivityPub::DeliveryWorker.perform_async(json.to_json, status.account_id, @account.inbox_url)
  end

  private

  # A repeated `Join` takes over the old one's ID, as the sender will look for
  # it in our `Accept`
  def participate!(event)
    with_redis_lock("join:#{event.id}:#{@account.id}") do
      participation = event.participations.find_or_initialize_by(account: @account)
      participation.update!(uri: @json['id'])
      participation
    end
  end
end
