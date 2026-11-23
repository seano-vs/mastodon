# frozen_string_literal: true

require 'rails_helper'

RSpec.describe REST::EventSerializer do
  subject { serialized_record_json(event, described_class) }

  let(:event) { Fabricate(:event, starts_at: '2026-12-05T15:30:00Z') }

  it 'serializes the event' do
    expect(subject).to eq(
      'name' => 'Central Park cleanup',
      'starts_at' => '2026-12-05T15:30:00.000Z',
      'ends_at' => nil,
      'time_zone' => 'America/New_York',
      'location' => 'Central Park',
      'online' => false,
      'cancelled' => false
    )
  end

  context 'when included in a status' do
    subject { serialized_record_json(event.status, REST::StatusSerializer, options: { scope: nil, scope_name: :current_user }) }

    it 'is exposed as `event`' do
      expect(subject['event']).to include('name' => 'Central Park cleanup')
    end
  end
end
