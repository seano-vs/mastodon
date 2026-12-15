# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Event do
  describe 'Normalizations' do
    it { is_expected.to normalize(:name).from("  Central\n Park  cleanup ").to('Central Park cleanup') }
    it { is_expected.to normalize(:location).from('  ').to(nil) }
    it { is_expected.to normalize(:time_zone).from('America/New_York').to('America/New_York') }
    it { is_expected.to normalize(:time_zone).from('Not/AZone').to(nil) }
    it { is_expected.to normalize(:time_zone).from('Eastern Time (US & Canada)').to('America/New_York') }
  end

  describe 'Validations' do
    subject { Fabricate.build(:event) }

    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_presence_of(:starts_at) }
    it { is_expected.to validate_length_of(:name).is_at_most(described_class::NAME_LENGTH_LOCAL_LIMIT) }
    it { is_expected.to validate_length_of(:location).is_at_most(described_class::LOCATION_LENGTH_LOCAL_LIMIT) }

    context 'when the status is remote' do
      subject { Fabricate.build(:event, status: Fabricate.build(:status, uri: 'https://example.com/statuses/1')) }

      it { is_expected.to validate_length_of(:name).is_at_most(described_class::NAME_LENGTH_HARD_LIMIT) }
      it { is_expected.to validate_length_of(:location).is_at_most(described_class::LOCATION_LENGTH_HARD_LIMIT) }
    end

    it { is_expected.to_not allow_value(DateTime.new(10_000, 1, 1)).for(:starts_at) }
    it { is_expected.to_not allow_value(DateTime.new(10_000, 1, 1)).for(:ends_at) }
    it { is_expected.to allow_value(nil).for(:ends_at) }

    it 'requires the end time to be after the start time' do
      expect(subject).to_not allow_value(subject.starts_at - 1.hour).for(:ends_at)
      expect(subject).to allow_value(subject.starts_at + 1.hour).for(:ends_at)
    end

    context 'when online' do
      subject { Fabricate.build(:event, online: true, location: nil) }

      it { is_expected.to allow_value('https://meet.example.com/cleanup').for(:location) }
      it { is_expected.to allow_value(nil).for(:location) }
      it { is_expected.to_not allow_value('Central Park').for(:location) }
      it { is_expected.to_not allow_value('javascript:alert(1)').for(:location) }
    end
  end

  describe 'state' do
    it 'only allows our own events to be scheduled or cancelled' do
      expect(Fabricate.build(:event, state: :postponed)).to_not be_valid
      expect(Fabricate.build(:event, state: :postponed, status: Fabricate.build(:status, uri: 'https://example.com/statuses/1'))).to be_valid
    end
  end

  describe '#joinable?' do
    let(:remote_status) { Fabricate.build(:status, uri: 'https://example.com/statuses/1') }

    it 'takes RSVPs to local events unless they are cancelled' do
      expect(Fabricate.build(:event)).to be_joinable
      expect(Fabricate.build(:event, state: :cancelled)).to_not be_joinable
    end

    it 'stops taking RSVPs once the event is over' do
      expect(Fabricate.build(:event, starts_at: 2.hours.ago, ends_at: 1.hour.from_now)).to be_joinable
      expect(Fabricate.build(:event, starts_at: 2.hours.ago, ends_at: 1.hour.ago)).to_not be_joinable
      expect(Fabricate.build(:event, starts_at: 2.days.ago)).to_not be_joinable
    end

    it 'only sends RSVPs to remote events that take them without approval' do
      expect(Fabricate.build(:event, status: remote_status, join_mode: 'free')).to be_joinable
      expect(Fabricate.build(:event, status: remote_status, join_mode: 'restricted')).to_not be_joinable
      expect(Fabricate.build(:event, status: remote_status, join_mode: nil)).to_not be_joinable
    end
  end

  describe '#end_time' do
    it 'ends an open-ended event with the day it starts on, in its time zone' do
      event = Fabricate.build(:event, starts_at: '2026-12-05T15:30:00Z', time_zone: 'America/New_York')

      expect(event.end_time.iso8601).to eq '2026-12-05T23:59:59-05:00'
    end
  end

  describe 'Callbacks' do
    let(:event) { Fabricate(:event) }

    it 'clears the cached status when updated' do
      keys = ["v3:statuses/#{event.status_id}", "statuses/show:v3:statuses/#{event.status_id}", "fan-out/#{event.status_id}"]
      keys.each { |key| Rails.cache.write(key, 'cached') }

      expect { event.update!(name: 'Prospect Park cleanup') }
        .to change { keys.filter_map { |key| Rails.cache.read(key) } }.to([])
    end
  end

  describe 'search' do
    let(:event) { Fabricate(:event, name: 'Central Park cleanup', location: 'Bethesda Terrace') }

    it 'includes the event in the searchable text of its status' do
      expect(event.status.searchable_text)
        .to include('Central Park cleanup')
        .and include('Bethesda Terrace')
    end
  end
end
