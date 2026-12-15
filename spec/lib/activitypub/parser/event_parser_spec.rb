# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ActivityPub::Parser::EventParser do
  subject { described_class.new(json) }

  let(:json) do
    {
      'type' => 'Event',
      'name' => 'Central Park cleanup',
      'startTime' => '2026-12-31T23:00:00Z',
      'timezone' => 'America/New_York',
      'location' => {
        'type' => 'Place',
        'name' => 'Central Park',
        'address' => {
          'type' => 'PostalAddress',
          'streetAddress' => '830 5th Ave',
          'addressLocality' => 'New York',
          'addressRegion' => 'NY',
          'addressCountry' => 'US',
        },
      },
    }
  end

  it 'parses the event attributes' do
    expect(subject).to be_valid
    expect(subject.attributes).to eq(
      name: 'Central Park cleanup',
      starts_at: '2026-12-31T23:00:00Z'.to_datetime,
      ends_at: nil,
      time_zone: 'America/New_York',
      location: 'Central Park, 830 5th Ave, New York, NY, US',
      online: false,
      state: :scheduled,
      join_mode: nil
    )
  end

  context 'with a plain text address and several locations' do
    let(:json) { super().merge('location' => [{ 'type' => 'Place', 'name' => 'Central Park', 'address' => '830 5th Ave' }, { 'type' => 'VirtualLocation', 'name' => 'Stream' }]) }

    it 'keeps the first location only' do
      expect(subject.location).to eq 'Central Park, 830 5th Ave'
    end
  end

  context 'without a name' do
    let(:json) { super().except('name') }

    it { is_expected.to_not be_valid }
  end

  context 'with an invalid start time' do
    let(:json) { super().merge('startTime' => 'tomorrow-ish') }

    it { is_expected.to_not be_valid }
  end

  context 'with a start time that is not a string' do
    let(:json) { super().merge('startTime' => 1_796_000_000) }

    it { is_expected.to_not be_valid }
  end

  context 'with a place without details before another one' do
    let(:json) { super().merge('location' => [{ 'type' => 'Place' }, { 'type' => 'Place', 'name' => 'Central Park' }]) }

    it 'uses the first location with usable details' do
      expect(subject.location).to eq 'Central Park'
    end
  end

  context 'with a virtual location' do
    let(:json) { super().merge('location' => { 'type' => 'VirtualLocation', 'name' => 'Video call', 'url' => 'https://meet.example.com/cleanup' }) }

    it 'is an online event linking to it' do
      expect(subject).to be_online
      expect(subject.location).to eq 'https://meet.example.com/cleanup'
    end
  end

  context 'with a virtual location whose link has no host' do
    let(:json) { super().merge('location' => { 'type' => 'VirtualLocation', 'url' => 'https://' }) }

    it 'is an online event without a link' do
      expect(subject).to be_online
      expect(subject.location).to be_nil
    end
  end

  context 'with a virtual location that is not a web link' do
    let(:json) { super().merge('location' => { 'type' => 'VirtualLocation', 'url' => 'javascript:alert(1)' }) }

    it 'is an online event without a link' do
      expect(subject).to be_online
      expect(subject.location).to be_nil
    end
  end

  context 'with an end time' do
    let(:json) { super().merge('endTime' => '2027-01-01T01:00:00Z') }

    it 'parses it' do
      expect(subject.ends_at).to eq '2027-01-01T01:00:00Z'.to_datetime
    end
  end

  context 'with an end time that is not meant to be displayed' do
    let(:json) { super().merge('endTime' => '2027-01-01T01:00:00Z', 'displayEndTime' => 'false') }

    it 'ignores it' do
      expect(subject.ends_at).to be_nil
    end
  end

  context 'with an end time before the start time' do
    let(:json) { super().merge('endTime' => '2026-12-31T22:00:00Z') }

    it 'ignores it' do
      expect(subject.ends_at).to be_nil
    end
  end

  {
    'https://w3id.org/fep/8a8e/EventCancelled' => :cancelled,
    'EventCancelled' => :cancelled,
    'EventScheduled' => :scheduled,
    'EventRescheduled' => :scheduled,
    'EventMovedOnline' => :scheduled,
    'EventTentative' => :tentative,
    'EventPostponed' => :postponed,
    'EventSomethingNew' => :unknown,
  }.each do |value, state|
    context "with an `eventStatus` of #{value}" do
      let(:json) { super().merge('eventStatus' => value) }

      it { expect(subject.state).to eq state }
    end
  end

  { 'CANCELLED' => :cancelled, 'CONFIRMED' => :scheduled, 'TENTATIVE' => :tentative }.each do |value, state|
    context "with a Mobilizon `status` of #{value}" do
      let(:json) { super().merge('status' => value, 'ical:status' => value) }

      it { expect(subject.state).to eq state }
    end
  end

  context 'with a postponed event that only has its previous start time' do
    let(:json) { super().except('startTime').merge('eventStatus' => 'EventPostponed', 'previousStartTime' => '2026-12-31T23:00:00Z') }

    it 'shows it at that time' do
      expect(subject).to be_valid
      expect(subject.attributes).to include(starts_at: '2026-12-31T23:00:00Z'.to_datetime, state: :postponed)
    end
  end

  context 'with an image' do
    let(:json) { super().merge('image' => { 'type' => 'Image', 'url' => 'https://example.com/flyer.jpg', 'name' => 'Flyer' }) }

    it 'returns it as a banner' do
      expect(subject.banner).to eq('type' => 'Image', 'url' => 'https://example.com/flyer.jpg', 'name' => 'Flyer')
    end
  end

  context 'with an image that is not a web link' do
    let(:json) { super().merge('image' => 'data:image/png;base64,AAAA') }

    it 'has no banner' do
      expect(subject.banner).to be_nil
    end
  end

  describe 'events from other software' do
    let(:json) { JSON.parse(file_fixture(fixture).read) }

    context 'with an in-person Mobilizon event' do
      let(:fixture) { 'activitypub/mobilizon-event.json' }

      it 'parses it' do
        expect(subject.attributes).to eq(
          name: 'Central Park volunteer cleanup',
          starts_at: '2026-12-16T15:00:00Z'.to_datetime,
          ends_at: '2026-12-16T18:00:00Z'.to_datetime,
          time_zone: 'America/New_York',
          location: 'Bethesda Terrace, Terrace Dr, New York, NY, United States',
          online: false,
          state: :scheduled,
          join_mode: 'free'
        )
      end
    end

    context 'with an online Mobilizon event' do
      let(:fixture) { 'activitypub/mobilizon-online-event.json' }

      it 'parses it, linking to where it takes place' do
        expect(subject.attributes).to include(
          name: 'NYC parks volunteers monthly call',
          ends_at: '2026-12-24T01:30:00Z'.to_datetime,
          location: 'https://meet.example.com/nyc-parks-volunteers',
          online: true
        )
        expect(subject.banner).to be_nil
      end
    end

    context 'with a cancelled LAUTI event' do
      let(:fixture) { 'activitypub/lauti-event.json' }

      it 'parses it, ignoring the end time it does not display' do
        expect(subject.attributes).to eq(
          name: 'Summer concert',
          starts_at: '2027-07-04T23:00:00Z'.to_datetime,
          ends_at: nil,
          time_zone: 'America/New_York',
          location: 'Prospect Park Bandshell, 95 Prospect Park West, Brooklyn, NY',
          online: false,
          state: :cancelled,
          join_mode: 'none'
        )
        expect(subject.banner).to include('url' => 'https://lauti.example/api/v1/media/concert.jpg')
      end
    end
  end

  context 'with a start time outside of the supported range' do
    let(:json) { super().merge('startTime' => '10000-01-01T00:00:00Z') }

    it { is_expected.to_not be_valid }
  end

  context 'with a start time in year 0, which `Event` rejects' do
    let(:json) { super().merge('startTime' => '0000-01-01T00:00:00Z') }

    it { is_expected.to_not be_valid }
  end

  context 'with an end time outside of the supported range' do
    let(:json) { super().merge('endTime' => '10000-01-01T00:00:00Z') }

    it { is_expected.to_not be_valid }
  end

  context 'with a start time without an offset' do
    let(:json) { super().merge('startTime' => '2026-12-31T18:00:00') }

    it 'reads it in the event\'s time zone' do
      expect(subject.starts_at).to eq '2026-12-31T23:00:00Z'.to_datetime
    end
  end

  context 'with a link over the hard limit' do
    let(:json) { super().merge('location' => { 'type' => 'VirtualLocation', 'url' => "https://meet.example.com/#{'a' * 3000}" }) }

    it 'ignores it rather than cutting it off' do
      expect(subject).to be_valid
      expect(subject.location).to be_nil
    end
  end

  context 'with a name that is not a string' do
    let(:json) { super().merge('name' => { 'en' => 'Central Park cleanup' }) }

    it { is_expected.to_not be_valid }
  end

  context 'with a name and location over the hard limits' do
    let(:json) { super().merge('name' => 'a' * 300, 'location' => { 'type' => 'Place', 'name' => 'b' * 3000 }) }

    it 'truncates them' do
      expect(subject.name.length).to eq Event::NAME_LENGTH_HARD_LIMIT
      expect(subject.location.length).to eq Event::LOCATION_LENGTH_HARD_LIMIT
    end
  end

  context 'with a name map' do
    let(:json) { super().except('name').merge('nameMap' => { 'es' => 'Limpieza de Central Park' }) }

    it 'uses the first name' do
      expect(subject.name).to eq 'Limpieza de Central Park'
    end
  end

  context 'with a location that is not a string' do
    let(:json) { super().merge('location' => { 'type' => 'Place', 'name' => ['Central Park'], 'address' => { 'addressLocality' => 42 } }) }

    it 'ignores it' do
      expect(subject.location).to be_nil
    end
  end

  context 'when the object is not an event' do
    let(:json) { super().merge('type' => 'Note') }

    it { is_expected.to_not be_valid }
  end
end
