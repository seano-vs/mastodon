# frozen_string_literal: true

module StatusesHelper
  VISIBLITY_ICONS = {
    public: 'globe',
    unlisted: 'lock_open',
    private: 'lock',
    direct: 'alternate_email',
  }.freeze

  def nothing_here(extra_classes = '')
    tag.div(class: ['nothing-here', extra_classes]) do
      t('accounts.nothing_here')
    end
  end

  def media_summary(status)
    attachments = { image: 0, video: 0, audio: 0 }

    status.ordered_media_attachments.each do |media|
      if media.video?
        attachments[:video] += 1
      elsif media.audio?
        attachments[:audio] += 1
      else
        attachments[:image] += 1
      end
    end

    text = attachments.to_a.reject { |_, value| value.zero? }.map { |key, value| I18n.t("statuses.attached.#{key}", count: value) }.join(' · ')

    return if text.blank?

    I18n.t('statuses.attached.description', attached: text)
  end

  def status_text_summary(status)
    return if status.spoiler_text.blank?

    I18n.t('statuses.content_warning', warning: status.spoiler_text)
  end

  def poll_summary(status)
    return unless status.preloadable_poll

    status.preloadable_poll.options.map { |o| "[ ] #{o}" }.join("\n")
  end

  def event_summary(event)
    [event_title(event), event_details_summary(event)].join(' · ')
  end

  def event_title(event)
    event.cancelled? ? "#{event.name} (#{t('events.cancelled')})" : event.name
  end

  def event_details_summary(event)
    location = event.location.presence || (t('events.online') if event.online?)

    [event_time_summary(event), location].compact_blank.join(' · ')
  end

  def event_time_summary(event)
    time_zone = event.time_zone.presence || 'UTC'
    starts_at = event.starts_at.in_time_zone(time_zone)
    return l(starts_at, format: :with_time_zone) if event.ends_at.nil?

    ends_at = event.ends_at.in_time_zone(time_zone)
    ends_at = l(ends_at, format: ends_at.to_date == starts_at.to_date ? :time : :default)

    "#{l(starts_at)} – #{ends_at} #{starts_at.strftime('%Z')}"
  end

  def status_classnames(status, is_quote)
    if is_quote
      'status--is-quote'
    elsif status.quote.present?
      'status--has-quote'
    end
  end

  def status_description(status)
    return event_status_description(status) if event_preview?(status)

    components = [[media_summary(status), status_text_summary(status)].compact_blank.join(' · ')]

    if status.spoiler_text.blank?
      components << status.text
      components << poll_summary(status)
    end

    components.compact_blank.join("\n\n")
  end

  def status_og_title(status)
    return event_title(status.event) if event_preview?(status)

    "#{display_name(status.account)} (#{acct(status.account)})"
  end

  # Link previews of events lead with what and when, as apps cut descriptions
  # short; any image is the preview's own. Content warnings hide all of it
  def event_preview?(status)
    status.with_event? && status.spoiler_text.blank?
  end

  # Signal cuts descriptions at this length without marking it
  EVENT_PREVIEW_LENGTH = 500

  def event_status_description(status)
    description = [event_details_summary(status.event), status.text].compact_blank.join("\n\n")
    truncate(description, length: EVENT_PREVIEW_LENGTH, separator: ' ', omission: '…', escape: false)
  end

  # This logic should be kept in sync with https://github.com/mastodon/mastodon/blob/425311e1d95c8a64ddac6c724fca247b8b893a82/app/javascript/mastodon/features/status/components/card.jsx#L160
  def preview_card_aspect_ratio_classname(preview_card)
    interactive = preview_card.type == 'video'
    large_image = (preview_card.image.present? && preview_card.width > preview_card.height) || interactive

    if large_image && interactive
      'status-card__image--video'
    elsif large_image
      'status-card__image--large'
    else
      'status-card__image--normal'
    end
  end

  def visibility_icon(status)
    VISIBLITY_ICONS[status.visibility.to_sym]
  end

  def prefers_autoplay?
    ActiveModel::Type::Boolean.new.cast(params[:autoplay]) || current_user&.setting_auto_play_gif
  end

  def render_seo_schema(object)
    serializer = begin
      case object
      when Status
        SEO::SocialMediaPostingSerializer
      when Account
        SEO::ProfilePageSerializer
      else
        raise ArgumentError
      end
    end

    json = ActiveModelSerializers::SerializableResource.new(
      object,
      serializer:,
      adapter: SEO::Adapter
    ).to_json

    # rubocop:disable-next Rails/OutputSafety
    content_tag(:script, json_escape(json).html_safe, type: 'application/ld+json')
  end
end
