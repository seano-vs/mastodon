# frozen_string_literal: true

# An RSVP to an event, as described by FEP-8a8e
class ActivityPub::JoinSerializer < ActivityPub::Serializer
  attributes :id, :type, :actor
  attribute :virtual_object, key: :object

  def id
    object.uri
  end

  def type
    'Join'
  end

  def actor
    ActivityPub::TagManager.instance.uri_for(object.account)
  end

  def virtual_object
    ActivityPub::TagManager.instance.uri_for(object.event.status)
  end
end
