# frozen_string_literal: true

# Withdraws an RSVP. Mobilizon only understands `Leave`, not `Undo` of the `Join`
class ActivityPub::LeaveSerializer < ActivityPub::Serializer
  attributes :id, :type, :actor
  attribute :virtual_object, key: :object

  def id
    [object.uri, '#leave'].join
  end

  def type
    'Leave'
  end

  def actor
    ActivityPub::TagManager.instance.uri_for(object.account)
  end

  def virtual_object
    ActivityPub::TagManager.instance.uri_for(object.event.status)
  end
end
