# frozen_string_literal: true

# Parses the event-specific properties of an `Event` object, following
# FEP-8a8e: https://w3id.org/fep/8a8e
class ActivityPub::Parser::EventParser
  include JsonLdHelper

  # `eventStatus` is used by FEP-8a8e, `status` by Mobilizon, with values
  # from iCalendar. Unrecognized ones must not look scheduled
  STATES = {
    'EventScheduled' => :scheduled,
    'EventRescheduled' => :scheduled,
    'EventMovedOnline' => :scheduled,
    'CONFIRMED' => :scheduled,
    'EventCancelled' => :cancelled,
    'CANCELLED' => :cancelled,
    'EventPostponed' => :postponed,
    'EventTentative' => :tentative,
    'TENTATIVE' => :tentative,
  }.freeze

  def initialize(json)
    @json = json
  end

  # An invalid event is converted to a link like other unsupported types,
  # rather than dropping the post. Its status does not exist yet
  def valid?
    return false unless equals_or_includes?(@json['type'], 'Event')

    event = Event.new(attributes)
    event.validate
    event.errors.attribute_names.excluding(:status).empty?
  end

  def attributes
    { name:, starts_at:, ends_at:, time_zone:, location:, online: online?, state:, join_mode: }
  end

  def join_mode
    @json['joinMode'] if @json['joinMode'].is_a?(String)
  end

  def name
    name = @json['name'].presence || (@json['nameMap'].values.first if @json['nameMap'].is_a?(Hash))
    # Truncate rather than error out to avoid missing the post entirely
    name[0, Event::NAME_LENGTH_HARD_LIMIT] if name.is_a?(String)
  end

  # Postponed events may only have the start time they had before
  def starts_at
    parse_time(@json['startTime'] || @json['previousStartTime'])
  end

  # An end time is only kept when it is meant to be displayed, as FEP-8a8e
  # requires one even for open-ended events
  def ends_at
    return if [false, 'false'].include?(@json['displayEndTime'])

    ends_at = parse_time(@json['endTime'])
    ends_at if ends_at.present? && starts_at.present? && ends_at > starts_at
  end

  def time_zone
    @json['timezone'] if @json['timezone'].is_a?(String)
  end

  def online?
    if primary_location.nil?
      @json['isOnline'] == true
    else
      virtual_location?(primary_location)
    end
  end

  # For online events, this is a link to where the event takes place
  def location
    if primary_location.nil?
      online_link if online?
    elsif virtual_location?(primary_location)
      http_url(primary_location['url'])
    else
      place_text(primary_location)
    end
  end

  def state
    value = @json.values_at('eventStatus', 'status', 'ical:status').find { |item| item.is_a?(String) }
    return :scheduled if value.nil?

    STATES.fetch(value.split(%r{[/#]}).last, :unknown)
  end

  # FEP-8a8e puts the event's banner or flyer in `image`, which is returned
  # in the shape of an attachment
  def banner
    image = as_array(@json['image']).first
    url = image.is_a?(Hash) ? url_to_href(image['url']) : image
    return if http_url(url).nil?

    { 'type' => 'Image', 'url' => url, 'name' => (image['name'] if image.is_a?(Hash)) }.compact
  end

  private

  # A time without an offset is in the event's time zone
  def parse_time(value)
    return unless value.is_a?(String)

    zone = ActiveSupport::TimeZone[time_zone.to_s] if Date._iso8601(value)[:offset].nil?
    zone ? zone.iso8601(value) : value.to_datetime
  rescue ArgumentError
    nil
  end

  # Only the first usable location is kept, as recommended for applications
  # that do not support multiple locations
  def primary_location
    return @primary_location if defined?(@primary_location)

    @primary_location = as_array(@json['location']).find do |item|
      item.is_a?(Hash) && (virtual_location?(item) || place_text(item).present?)
    end
  end

  def virtual_location?(item)
    equals_or_includes?(item['type'], 'VirtualLocation')
  end

  def place_text(place)
    text = [place['name'], address(place['address'])].grep(String).compact_blank.uniq.join(', ')
    text[0, Event::LOCATION_LENGTH_HARD_LIMIT].presence
  end

  def address(value)
    case value
    when String
      value
    when Hash
      value.values_at('streetAddress', 'addressLocality', 'addressRegion', 'addressCountry').grep(String).compact_blank.join(', ')
    end
  end

  # Mobilizon has no location for online events, and links to them instead
  def online_link
    links = as_array(@json['attachment']).select { |item| item.is_a?(Hash) && equals_or_includes?(item['type'], 'Link') }
    links.filter_map { |link| http_url(link['href']) }.first
  end

  # Same rules as the `URLValidator` on `Event#location`, so that an unusable
  # link only loses the link. A cut off link would lead somewhere else
  def http_url(value)
    return unless value.is_a?(String) && value.start_with?('https://', 'http://') && value.length <= Event::LOCATION_LENGTH_HARD_LIMIT

    value if Addressable::URI.parse(value).host.present?
  rescue Addressable::URI::InvalidURIError
    nil
  end
end
