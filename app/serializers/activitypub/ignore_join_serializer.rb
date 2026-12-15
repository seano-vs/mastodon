# frozen_string_literal: true

# Turns down a remote RSVP to a local event that takes none. Like `Accept`, it
# embeds the `Join`
class ActivityPub::IgnoreJoinSerializer < ActivityPub::Serializer
  attributes :id, :type, :actor

  has_one :object, serializer: ActivityPub::JoinSerializer

  def id
    [ActivityPub::TagManager.instance.uri_for(object.event.status), '#ignores/joins/', Digest::SHA256.hexdigest(object.uri)].join
  end

  def type
    'Ignore'
  end

  def actor
    ActivityPub::TagManager.instance.uri_for(object.event.status.account)
  end
end
