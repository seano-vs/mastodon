# frozen_string_literal: true

# Confirms a remote RSVP to a local event; Mobilizon finds its participant by
# the embedded `Join`'s ID
class ActivityPub::AcceptJoinSerializer < ActivityPub::Serializer
  attributes :id, :type, :actor

  has_one :object, serializer: ActivityPub::JoinSerializer

  def id
    [ActivityPub::TagManager.instance.uri_for(object.event.status), '#accepts/joins/', object.id].join
  end

  def type
    'Accept'
  end

  def actor
    ActivityPub::TagManager.instance.uri_for(object.event.status.account)
  end
end
