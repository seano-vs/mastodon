# frozen_string_literal: true

class ActivityPub::NoteSerializer < ActivityPub::Serializer
  include FormattingHelper
  include JsonLdHelper

  context_extensions :atom_uri, :conversation, :sensitive, :voters_count, :quotes, :interaction_policies, :events

  attributes :id, :type, :summary,
             :in_reply_to, :published, :url,
             :attributed_to, :to, :cc, :sensitive,
             :atom_uri, :in_reply_to_atom_uri,
             :conversation, :context

  attribute :content
  attribute :content_map, if: :language?
  attribute :updated, if: :edited?

  has_many :virtual_attachments, key: :attachment
  has_many :virtual_tags, key: :tag

  has_one :replies, serializer: ActivityPub::CollectionSerializer, if: :local?
  has_one :likes, serializer: ActivityPub::CollectionSerializer, if: :local?
  has_one :shares, serializer: ActivityPub::CollectionSerializer, if: :local?

  has_many :poll_options, key: :one_of, if: :poll_and_not_multiple?
  has_many :poll_options, key: :any_of, if: :poll_and_multiple?

  # Polls and events cannot be combined, so they share `endTime`
  attribute :end_time, if: :end_time?
  attribute :display_end_time, if: :open_ended_event?
  attribute :closed, if: :poll_and_expired?

  attribute :voters_count, if: :poll_and_voters_count?

  attribute :name, if: :event?
  attribute :start_time, if: :event?
  attribute :timezone, if: :event_time_zone?
  attribute :location, if: :event_location?
  attribute :event_status, if: :event?
  attribute :join_mode, if: :event?
  has_one :event_banner, key: :image, if: :event_banner?, serializer: ActivityPub::EventBannerSerializer

  attribute :quote, if: :quote?
  attribute :quote, key: :_misskey_quote, if: :serializable_quote?
  attribute :quote, key: :quote_uri, if: :serializable_quote?
  attribute :quote_authorization, if: :quote_authorization?

  attribute :interaction_policy

  def id
    ActivityPub::TagManager.instance.uri_for(object)
  end

  def type
    if object.preloadable_poll
      'Question'
    elsif object.event
      'Event'
    else
      'Note'
    end
  end

  def summary
    object.spoiler_text.presence
  end

  def content
    status_content_format(object)
  end

  def content_map
    { object.language => content }
  end

  def replies
    replies = object.self_replies(5).pluck(:id, :uri)
    last_id = replies.last&.first

    ActivityPub::CollectionPresenter.new(
      type: :unordered,
      id: ActivityPub::TagManager.instance.replies_uri_for(object),
      first: ActivityPub::CollectionPresenter.new(
        type: :unordered,
        part_of: ActivityPub::TagManager.instance.replies_uri_for(object),
        items: replies.map(&:second),
        next: last_id ? ActivityPub::TagManager.instance.replies_uri_for(object, page: true, min_id: last_id) : ActivityPub::TagManager.instance.replies_uri_for(object, page: true, only_other_accounts: true)
      )
    )
  end

  def likes
    ActivityPub::CollectionPresenter.new(
      id: ActivityPub::TagManager.instance.likes_uri_for(object),
      type: :unordered,
      size: object.favourites_count
    )
  end

  def shares
    ActivityPub::CollectionPresenter.new(
      id: ActivityPub::TagManager.instance.shares_uri_for(object),
      type: :unordered,
      size: object.reblogs_count
    )
  end

  def language?
    object.language.present?
  end

  delegate :edited?, to: :object

  def in_reply_to
    return unless object.reply? && !object.thread.nil?

    if object.thread.uri.nil? || object.thread.uri.start_with?('http')
      ActivityPub::TagManager.instance.uri_for(object.thread)
    else
      object.thread.url
    end
  end

  def published
    object.created_at.iso8601
  end

  def updated
    object.edited_at.iso8601
  end

  def url
    ActivityPub::TagManager.instance.url_for(object)
  end

  def attributed_to
    ActivityPub::TagManager.instance.uri_for(object.account)
  end

  def to
    ActivityPub::TagManager.instance.to(object)
  end

  def cc
    ActivityPub::TagManager.instance.cc(object)
  end

  def sensitive
    object.account.sensitized? || object.sensitive
  end

  def virtual_attachments
    object.ordered_media_attachments + [object.preview_card].compact
  end

  def virtual_tags
    object.active_mentions.to_a.sort_by(&:id) + object.tags + object.emojis + object.tagged_objects.filter_map(&:object)
  end

  def atom_uri
    return unless object.local?

    OStatus::TagManager.instance.uri_for(object)
  end

  def in_reply_to_atom_uri
    return unless object.reply? && !object.thread.nil?

    OStatus::TagManager.instance.uri_for(object.thread)
  end

  def conversation
    return if object.conversation.nil?

    if object.conversation.uri?
      object.conversation.uri
    else
      # This means `parent_status_id` and `parent_account_id` must *not* get backfilled
      ActivityPub::TagManager.instance.uri_for(object.conversation) || OStatus::TagManager.instance.unique_tag(object.conversation.created_at, object.conversation.id, 'Conversation')
    end
  end

  def context
    return if object.conversation.nil?

    uri = ActivityPub::TagManager.instance.uri_for(object.conversation)
    uri unless unsupported_uri_scheme?(uri)
  end

  def local?
    object.account.local?
  end

  def poll_options
    object.preloadable_poll.loaded_options
  end

  def poll_and_multiple?
    object.preloadable_poll&.multiple?
  end

  def poll_and_not_multiple?
    object.preloadable_poll && !object.preloadable_poll.multiple?
  end

  def closed
    object.preloadable_poll.expires_at.iso8601
  end

  def end_time
    return closed if object.preloadable_poll

    (object.event.ends_at || open_ended_event_end).iso8601
  end

  def end_time?
    poll_and_expires? || event?
  end

  def display_end_time
    false
  end

  def open_ended_event?
    event? && object.event.ends_at.nil?
  end

  # FEP-8a8e requires an end time even for open-ended events, which are taken
  # to end with the day they start on
  def open_ended_event_end
    object.event.starts_at.in_time_zone(object.event.time_zone || 'UTC').end_of_day
  end

  def voters_count
    object.preloadable_poll.voters_count
  end

  def poll_and_expires?
    object.preloadable_poll&.expires_at&.present?
  end

  def poll_and_expired?
    object.preloadable_poll&.expired?
  end

  def poll_and_voters_count?
    object.preloadable_poll&.voters_count
  end

  def event?
    object.event.present?
  end

  def event_time_zone?
    object.event&.time_zone.present?
  end

  # Online events without a link are still marked as online
  def event_location?
    object.event.present? && (object.event.online? || object.event.location.present?)
  end

  def name
    object.event.name
  end

  def start_time
    object.event.starts_at.iso8601
  end

  def timezone
    object.event.time_zone
  end

  def location
    if object.event.online?
      { type: 'VirtualLocation', url: object.event.location }.compact
    else
      { type: 'Place', name: object.event.location }
    end
  end

  def event_status
    object.event.cancelled? ? 'EventCancelled' : 'EventScheduled'
  end

  # The first image attached to an event post is its banner
  def event_banner
    object.ordered_media_attachments.find(&:image?)
  end

  def event_banner?
    event? && event_banner.present?
  end

  # Anyone who can see the event may RSVP, and is accepted right away
  def join_mode
    'free'
  end

  def quote?
    object.quote&.present?
  end

  def serializable_quote?
    object.quote&.quoted_status&.present?
  end

  def quote_authorization?
    object.quote.present? && ActivityPub::TagManager.instance.approval_uri_for(object.quote).present?
  end

  def quote
    # TODO: handle inlining self-quotes
    object.quote.quoted_status.present? ? ActivityPub::TagManager.instance.uri_for(object.quote.quoted_status) : { type: 'Tombstone' }
  end

  def quote_authorization
    ActivityPub::TagManager.instance.approval_uri_for(object.quote)
  end

  def interaction_policy
    approved_uris = []

    # On outgoing posts, only automatic approval is supported
    policy = object.quote_interaction_policy.automatic
    approved_uris << ActivityPub::TagManager::COLLECTIONS[:public] if policy.public?
    approved_uris << ActivityPub::TagManager.instance.followers_uri_for(object.account) if policy.followers?
    approved_uris << ActivityPub::TagManager.instance.following_uri_for(object.account) if policy.following?
    approved_uris << ActivityPub::TagManager.instance.uri_for(object.account) if approved_uris.empty?

    {
      canQuote: {
        automaticApproval: approved_uris,
      },
    }
  end

  class PreviewCardSerializer < ActivityPub::Serializer
    attributes :type, :href

    def type
      'Link'
    end

    def href
      object.original_url.presence || object.url
    end
  end

  class MediaAttachmentSerializer < ActivityPub::Serializer
    context_extensions :blurhash, :focal_point

    include RoutingHelper

    attributes :type, :media_type, :url, :name, :blurhash
    attribute :focal_point, if: :focal_point?
    attribute :width, if: :width?
    attribute :height, if: :height?
    attribute :duration, if: :duration?

    has_one :icon, serializer: ActivityPub::ImageSerializer, if: :thumbnail?

    def type
      'Document'
    end

    def name
      object.description
    end

    def media_type
      object.file_content_type
    end

    def url
      object.local? ? full_asset_url(object.file.url(:original, false)) : object.remote_url
    end

    def focal_point?
      object.file.meta.is_a?(Hash) && object.file.meta['focus'].is_a?(Hash)
    end

    def focal_point
      [object.file.meta['focus']['x'], object.file.meta['focus']['y']]
    end

    def icon
      object.thumbnail
    end

    def thumbnail?
      object.thumbnail.present?
    end

    def width?
      object.file.meta&.dig('original', 'width').present?
    end

    def height?
      object.file.meta&.dig('original', 'height').present?
    end

    def duration?
      object.file.meta&.dig('original', 'duration').present?
    end

    def width
      object.file.meta.dig('original', 'width')
    end

    def height
      object.file.meta.dig('original', 'height')
    end

    def duration
      object.file.meta.dig('original', 'duration').seconds.iso8601
    end
  end

  class MentionSerializer < ActivityPub::Serializer
    attributes :type, :href, :name

    def type
      'Mention'
    end

    def href
      ActivityPub::TagManager.instance.uri_for(object.account)
    end

    def name
      "@#{object.account.acct}"
    end
  end

  class TagSerializer < ActivityPub::Serializer
    context_extensions :hashtag

    include RoutingHelper

    attributes :type, :href, :name

    def type
      'Hashtag'
    end

    def href
      tag_url(object)
    end

    def name
      "##{object.name}"
    end
  end

  class CustomEmojiSerializer < ActivityPub::EmojiSerializer; end

  class CollectionSerializer < ActivityPub::FeaturedCollectionSerializer; end

  class OptionSerializer < ActivityPub::Serializer
    class RepliesSerializer < ActivityPub::Serializer
      attributes :type, :total_items

      def type
        'Collection'
      end

      def total_items
        object.votes_count
      end
    end

    attributes :type, :name

    has_one :replies, serializer: ActivityPub::NoteSerializer::OptionSerializer::RepliesSerializer

    def type
      'Note'
    end

    def name
      object.title
    end

    def replies
      object
    end
  end
end
