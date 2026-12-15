# frozen_string_literal: true

class ActivityPub::EventBannerSerializer < ActivityPub::Serializer
  include RoutingHelper

  attributes :type, :media_type, :url, :name

  def type
    'Image'
  end

  def media_type
    object.file_content_type
  end

  def url
    full_asset_url(object.file.url(:original, false))
  end

  # Mobilizon names the file after this, and drops a banner without one
  def name
    object.description.presence || object.status.event.name
  end
end
