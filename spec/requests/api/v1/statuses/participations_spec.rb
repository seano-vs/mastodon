# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Participations', feature: :outgoing_events do
  let(:user)    { Fabricate(:user) }
  let(:scopes)  { 'write:statuses' }
  let(:token)   { Fabricate(:accessible_access_token, resource_owner_id: user.id, scopes: scopes) }
  let(:headers) { { 'Authorization' => "Bearer #{token.token}" } }

  let(:event) { Fabricate(:event) }
  let(:status) { event.status }

  describe 'POST /api/v1/statuses/:status_id/participate' do
    subject { post "/api/v1/statuses/#{status.id}/participate", headers: headers }

    it_behaves_like 'forbidden for wrong scope', 'read read:statuses'

    it 'RSVPs to the event', :aggregate_failures do
      subject

      expect(response).to have_http_status(200)
      expect(response.parsed_body[:event]).to include(participating: true, participants_count: 1)
    end

    context 'when the event is remote' do
      let(:organizer) { Fabricate(:account, domain: 'example.com', protocol: :activitypub, inbox_url: 'https://example.com/inbox') }
      let(:event) { Fabricate(:event, join_mode: 'free', status: Fabricate(:status, account: organizer, uri: 'https://example.com/statuses/1')) }

      it 'sends a Join to the organizer', :aggregate_failures do
        expect { subject }
          .to enqueue_sidekiq_job(ActivityPub::DeliveryWorker)
          .with(match_json_values(type: 'Join', object: 'https://example.com/statuses/1'), user.account.id, organizer.inbox_url)

        expect(response.parsed_body[:event]).to include(participating: true, participants_count: nil)
      end
    end

    context 'when the remote event needs approval to join' do
      let(:event) { Fabricate(:event, join_mode: 'restricted', status: Fabricate(:status, account: Fabricate(:account, domain: 'example.com'), uri: 'https://example.com/statuses/1')) }

      it 'refuses the RSVP' do
        subject

        expect(response).to have_http_status(422)
      end
    end

    context 'when already going' do
      before { event.participations.create!(account: user.account) }

      it 'keeps the one RSVP' do
        expect { subject }.to_not(change { event.participations.count })
        expect(response).to have_http_status(200)
      end
    end

    context 'when the event is cancelled' do
      let(:event) { Fabricate(:event, state: :cancelled) }

      it 'refuses the RSVP' do
        subject

        expect(response).to have_http_status(422)
      end
    end

    context 'when the post has no event' do
      let(:status) { Fabricate(:status) }

      it 'returns http not found' do
        subject

        expect(response).to have_http_status(404)
      end
    end

    context 'when the feature is disabled' do
      before { allow(Mastodon::Feature).to receive(:outgoing_events_enabled?).and_return(false) }

      it 'returns http not found' do
        subject

        expect(response).to have_http_status(404)
      end
    end
  end

  describe 'POST /api/v1/statuses/:status_id/unparticipate' do
    subject { post "/api/v1/statuses/#{status.id}/unparticipate", headers: headers }

    let(:organizer) { Fabricate(:account, domain: 'example.com', protocol: :activitypub, inbox_url: 'https://example.com/inbox') }
    let(:event) { Fabricate(:event, join_mode: 'free', status: Fabricate(:status, account: organizer, uri: 'https://example.com/statuses/1')) }

    before { ParticipateService.new.call(user.account, status) }

    it 'withdraws the RSVP and sends a Leave to the organizer', :aggregate_failures do
      expect { subject }
        .to enqueue_sidekiq_job(ActivityPub::DeliveryWorker)
        .with(match_json_values(type: 'Leave', object: 'https://example.com/statuses/1'), user.account.id, organizer.inbox_url)

      expect(response.parsed_body[:event]).to include(participating: false)
    end

    context 'when the post is no longer visible' do
      before { status.update!(visibility: :private) }

      it 'still withdraws the RSVP' do
        expect { subject }
          .to change { event.reload.participants_count }.from(1).to(0)

        expect(response).to have_http_status(200)
      end
    end

    context 'when the post is not visible and the user is not going' do
      subject { post "/api/v1/statuses/#{private_status.id}/unparticipate", headers: headers }

      let(:private_status) { Fabricate(:event, status: Fabricate(:status, visibility: :private)).status }

      it 'returns http not found' do
        subject

        expect(response).to have_http_status(404)
      end
    end

    context 'when the post has no event' do
      subject { post "/api/v1/statuses/#{Fabricate(:status).id}/unparticipate", headers: headers }

      it 'returns http not found' do
        subject

        expect(response).to have_http_status(404)
      end
    end
  end
end
