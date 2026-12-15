# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ActivityPub::Activity::Join do
  subject { described_class.new(json, sender) }

  let(:sender) { Fabricate(:account, domain: 'example.com', inbox_url: 'https://example.com/inbox') }
  let(:status) { Fabricate(:status, visibility: :public) }

  let(:json) do
    {
      '@context': 'https://www.w3.org/ns/activitystreams',
      id: 'https://example.com/joins/1',
      type: 'Join',
      actor: ActivityPub::TagManager.instance.uri_for(sender),
      object: ActivityPub::TagManager.instance.uri_for(status),
    }.deep_stringify_keys
  end

  describe '#perform' do
    context 'when the object is a local event' do
      let!(:event) { Fabricate(:event, status: status) }

      it 'records the RSVP and accepts it', :aggregate_failures do
        expect { subject.perform }
          .to change { event.reload.participants_count }.from(0).to(1)
          .and enqueue_sidekiq_job(ActivityPub::DeliveryWorker)
          .with(match_json_values(type: 'Accept', object: include(id: 'https://example.com/joins/1', type: 'Join')), status.account_id, sender.inbox_url)

        expect(event.participations.find_by(account: sender).uri).to eq 'https://example.com/joins/1'
      end

      context 'when its Undo arrived first' do
        before do
          undo = { 'type' => 'Undo', 'actor' => ActivityPub::TagManager.instance.uri_for(sender), 'object' => 'https://example.com/joins/1' }
          ActivityPub::Activity::Undo.new(undo, sender).perform
        end

        it 'does not record the RSVP' do
          expect { subject.perform }
            .to_not(change { event.reload.participants_count })
        end
      end

      context 'when the sender is already going' do
        before { event.participations.create!(account: sender, uri: 'https://example.com/joins/0') }

        it 'takes over the new Join ID without counting it twice', :aggregate_failures do
          expect { subject.perform }
            .to_not(change { event.reload.participants_count })

          expect(event.participations.find_by(account: sender).uri).to eq 'https://example.com/joins/1'
        end
      end
    end

    context 'when the object is a cancelled local event' do
      before { Fabricate(:event, status: status, state: :cancelled) }

      it 'answers with an Ignore activity' do
        expect { subject.perform }
          .to enqueue_sidekiq_job(ActivityPub::DeliveryWorker)
          .with(match_json_values(type: 'Ignore', object: include(id: 'https://example.com/joins/1')), status.account_id, sender.inbox_url)
      end
    end

    context 'when the object is a local post without an event' do
      it 'does not answer' do
        expect { subject.perform }
          .to_not enqueue_sidekiq_job(ActivityPub::DeliveryWorker)
      end
    end

    context 'when the author blocks the sender' do
      before do
        Fabricate(:event, status: status)
        status.account.block!(sender)
      end

      it 'does not answer' do
        expect { subject.perform }
          .to_not enqueue_sidekiq_job(ActivityPub::DeliveryWorker)
      end
    end

    context 'when the activity has no valid ID' do
      let(:json) { super().merge('id' => 42) }

      before { Fabricate(:event, status: status) }

      it 'does not answer' do
        expect { subject.perform }
          .to_not enqueue_sidekiq_job(ActivityPub::DeliveryWorker)
      end
    end

    context 'when the activity ID is on another host than the sender' do
      let(:json) { super().merge('id' => 'https://other.example/joins/1') }

      before { Fabricate(:event, status: status) }

      it 'does not answer' do
        expect { subject.perform }
          .to_not enqueue_sidekiq_job(ActivityPub::DeliveryWorker)
      end
    end

    context 'when the object is a remote event' do
      let(:status) { Fabricate(:status, account: Fabricate(:account, domain: 'other.example'), uri: 'https://other.example/statuses/1') }
      let!(:event) { Fabricate(:event, status: status, join_mode: 'free') }

      it 'neither records nor answers it', :aggregate_failures do
        expect { subject.perform }
          .to_not enqueue_sidekiq_job(ActivityPub::DeliveryWorker)

        expect(event.reload.participants_count).to eq 0
      end
    end

    context 'when the sender has no inbox' do
      before do
        Fabricate(:event, status: status)
        sender.update_column(:inbox_url, '')
      end

      it 'does not answer' do
        expect { subject.perform }
          .to_not enqueue_sidekiq_job(ActivityPub::DeliveryWorker)
      end
    end

    context 'when the event is not visible to the sender' do
      let(:status) { Fabricate(:status, visibility: :private) }

      before { Fabricate(:event, status: status) }

      it 'does not answer' do
        expect { subject.perform }
          .to_not enqueue_sidekiq_job(ActivityPub::DeliveryWorker)
      end
    end
  end
end
