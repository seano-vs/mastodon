# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ActivityPub::Activity::Ignore do
  subject { described_class.new(json, organizer) }

  let(:organizer) { Fabricate(:account, domain: 'example.com') }
  let(:event) { Fabricate(:event, join_mode: 'free', status: Fabricate(:status, account: organizer, uri: 'https://example.com/statuses/1')) }
  let!(:participation) { event.participations.create!(account: Fabricate(:account)) }

  let(:json) do
    {
      '@context': 'https://www.w3.org/ns/activitystreams',
      id: 'https://example.com/ignores/1',
      type: 'Ignore',
      actor: ActivityPub::TagManager.instance.uri_for(organizer),
      object: participation.uri,
    }.deep_stringify_keys
  end

  describe '#perform' do
    it 'withdraws our RSVP' do
      expect { subject.perform }
        .to change { event.reload.participants_count }.from(1).to(0)
    end

    context 'when sent by someone other than the organizer' do
      subject { described_class.new(json, Fabricate(:account, domain: 'example.org')) }

      it 'keeps our RSVP' do
        expect { subject.perform }
          .to_not(change { event.reload.participants_count })
      end
    end
  end
end
