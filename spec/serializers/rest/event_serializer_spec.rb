# frozen_string_literal: true

require 'rails_helper'

RSpec.describe REST::EventSerializer do
  subject { serialized_record_json(event, described_class, options: { scope: nil, scope_name: :current_user }) }

  let(:event) { Fabricate(:event, starts_at: '2026-12-05T15:30:00Z') }

  before { travel_to '2026-12-01T00:00:00Z' }

  it 'serializes the event' do
    expect(subject).to eq(
      'name' => 'Central Park cleanup',
      'starts_at' => '2026-12-05T15:30:00.000Z',
      'ends_at' => nil,
      'time_zone' => 'America/New_York',
      'location' => 'Central Park',
      'online' => false,
      'state' => 'scheduled',
      'participants_count' => 0,
      'joinable' => true
    )
  end

  context 'when the event is remote' do
    let(:event) { Fabricate(:event, status: Fabricate(:status, account: Fabricate(:account, domain: 'example.com'), uri: 'https://example.com/statuses/1')) }

    it 'hides the RSVP count, as we only see some of them' do
      expect(subject['participants_count']).to be_nil
    end
  end

  context 'when the event is remote and needs approval to join' do
    let(:event) { Fabricate(:event, join_mode: 'restricted', status: Fabricate(:status, account: Fabricate(:account, domain: 'example.com'), uri: 'https://example.com/statuses/1')) }

    it 'takes no RSVPs from us, as we cannot show one waiting for approval' do
      expect(subject['joinable']).to be false
    end
  end

  context 'when signed in' do
    subject { serialized_record_json(event, described_class, options: { scope: user, scope_name: :current_user }) }

    let(:user) { Fabricate(:user) }

    it 'says whether the user is going' do
      expect { event.participations.create!(account: user.account) }
        .to change { serialized_record_json(event.reload, described_class, options: { scope: user, scope_name: :current_user })['participating'] }
        .from(false).to(true)
    end
  end

  context 'when included in a status' do
    subject { serialized_record_json(event.status, REST::StatusSerializer, options: { scope: nil, scope_name: :current_user }) }

    it 'is exposed as `event`' do
      expect(subject['event']).to include('name' => 'Central Park cleanup')
    end
  end
end
