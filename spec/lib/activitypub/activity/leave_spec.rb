# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ActivityPub::Activity::Leave do
  subject { described_class.new(json, sender) }

  let(:sender) { Fabricate(:account, domain: 'example.com') }
  let(:event) { Fabricate(:event) }

  let(:json) do
    {
      '@context': 'https://www.w3.org/ns/activitystreams',
      id: 'https://example.com/leaves/1',
      type: 'Leave',
      actor: ActivityPub::TagManager.instance.uri_for(sender),
      object: ActivityPub::TagManager.instance.uri_for(event.status),
    }.deep_stringify_keys
  end

  describe '#perform' do
    before { event.participations.create!(account: sender, uri: 'https://example.com/joins/1') }

    it 'withdraws the RSVP' do
      expect { subject.perform }
        .to change { event.reload.participants_count }.from(1).to(0)
    end

    context 'when sent by someone else' do
      subject { described_class.new(json, Fabricate(:account, domain: 'example.com')) }

      it 'keeps the RSVP' do
        expect { subject.perform }
          .to_not(change { event.reload.participants_count })
      end
    end
  end
end
