# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ActivityPub::NoteSerializer do
  subject { serialized_record_json(parent, described_class, adapter: ActivityPub::Adapter) }

  let!(:account) { Fabricate(:account) }
  let!(:other) { Fabricate(:account) }
  let!(:parent) { Fabricate(:status, account: account, visibility: :public, language: 'zh-TW') }
  let!(:reply_by_account_first) { Fabricate(:status, account: account, thread: parent, visibility: :public) }
  let!(:reply_by_account_next) { Fabricate(:status, account: account, thread: parent, visibility: :public) }
  let!(:reply_by_other_first) { Fabricate(:status, account: other, thread: parent, visibility: :public) }
  let!(:reply_by_account_third) { Fabricate(:status, account: account, thread: parent, visibility: :public) }
  let!(:reply_by_account_visibility_direct) { Fabricate(:status, account: account, thread: parent, visibility: :direct) }

  it 'has the expected shape and replies collection' do
    expect(subject).to include({
      '@context' => include('https://www.w3.org/ns/activitystreams'),
      'type' => 'Note',
      'attributedTo' => ActivityPub::TagManager.instance.uri_for(account),
      'contentMap' => include({
        'zh-TW' => a_kind_of(String),
      }),
      'replies' => replies_collection_values,
      'context' => ActivityPub::TagManager.instance.uri_for(parent.conversation),
    })
  end

  def replies_collection_values
    include(
      'type' => eql('Collection'),
      'first' => include(
        'type' => eql('CollectionPage'),
        'items' => reply_items
      )
    )
  end

  def reply_items
    include(reply_by_account_first.uri, reply_by_account_next.uri, reply_by_account_third.uri) # Public self replies
      .and(not_include(reply_by_other_first.uri)) # Replies from others
      .and(not_include(reply_by_account_visibility_direct.uri)) # Replies with direct visibility
  end

  context 'with tagged featured collections' do
    let(:collection) { Fabricate(:collection) }

    before do
      parent.tagged_objects.create!(object: collection, ap_type: 'FeaturedCollection', uri: ActivityPub::TagManager.instance.uri_for(collection))
    end

    it 'has the expected shape' do
      expect(subject).to include({
        'type' => 'Note',
        'tag' => include(
          a_hash_including({
            'type' => 'FeaturedCollection',
            'id' => ActivityPub::TagManager.instance.uri_for(collection),
          })
        ),
      })
    end
  end

  context 'with a quote' do
    let(:quoted_status) { Fabricate(:status) }
    let!(:quote) { Fabricate(:quote, status: parent, quoted_status: quoted_status, state: :accepted) }

    it 'has the expected shape' do
      expect(subject).to include({
        'type' => 'Note',
        'quote' => ActivityPub::TagManager.instance.uri_for(quote.quoted_status),
        'quoteUri' => ActivityPub::TagManager.instance.uri_for(quote.quoted_status),
        '_misskey_quote' => ActivityPub::TagManager.instance.uri_for(quote.quoted_status),
        'quoteAuthorization' => ActivityPub::TagManager.instance.approval_uri_for(quote),
      })
    end
  end

  context 'with a deleted quote' do
    let(:quoted_status) { Fabricate(:status) }

    before do
      Fabricate(:quote, status: parent, quoted_status: nil, state: :accepted)
    end

    it 'has the expected shape' do
      expect(subject).to include({
        'type' => 'Note',
        'quote' => { 'type' => 'Tombstone' },
      })
    end
  end

  context 'with a quote policy' do
    let(:parent) { Fabricate(:status, quote_approval_policy: InteractionPolicy::POLICY_FLAGS[:followers] << 16) }

    it 'has the expected shape' do
      expect(subject).to include({
        'type' => 'Note',
        'interactionPolicy' => a_hash_including(
          'canQuote' => a_hash_including(
            'automaticApproval' => [ActivityPub::TagManager.instance.followers_uri_for(parent.account)]
          )
        ),
      })
    end
  end

  context 'with a preview card' do
    let(:preview_card) { Fabricate(:preview_card) }

    before do
      PreviewCardsStatus.create(status: parent, preview_card: preview_card)
    end

    it 'has the expected shape (using FEP-8967)' do
      expect(subject).to include({
        'type' => 'Note',
        'attachment' => contain_exactly(
          a_hash_including(
            'href' => preview_card.url
          )
        ),
      })
    end
  end

  context 'with an event' do
    let!(:event) { Fabricate(:event, status: parent) }

    it 'has the expected shape (using FEP-8a8e)' do
      expect(subject).to include({
        'type' => 'Event',
        'name' => 'Central Park cleanup',
        'startTime' => event.starts_at.iso8601,
        'timezone' => 'America/New_York',
        'location' => { 'type' => 'Place', 'name' => 'Central Park' },
        'eventStatus' => 'EventScheduled',
        'joinMode' => 'free',
        'endTime' => event.starts_at.in_time_zone('America/New_York').end_of_day.iso8601,
        'displayEndTime' => false,
      })
      expect(subject).to_not include('image')
    end

    context 'with an end time, cancelled' do
      let!(:event) { Fabricate(:event, status: parent, ends_at: 3.days.from_now.change(usec: 0) + 2.hours, state: :cancelled) }

      it 'includes them' do
        expect(subject).to include({
          'endTime' => event.ends_at.iso8601,
          'eventStatus' => 'EventCancelled',
        })
        expect(subject).to_not include('displayEndTime')
      end
    end

    context 'when online' do
      let!(:event) { Fabricate(:event, status: parent, online: true, location: 'https://meet.example.com/nyc-parks') }

      it 'uses a virtual location' do
        expect(subject).to include({
          'location' => { 'type' => 'VirtualLocation', 'url' => 'https://meet.example.com/nyc-parks' },
        })
      end
    end

    context 'when online without a link' do
      let!(:event) { Fabricate(:event, status: parent, online: true, location: nil) }

      it 'still marks it as online' do
        expect(subject).to include({ 'location' => { 'type' => 'VirtualLocation' } })
      end
    end

    context 'with an image attached' do
      let!(:media) { Fabricate(:media_attachment, account: account, status: parent, type: :image, description: 'Volunteers at Bethesda Terrace') }

      before { parent.update!(ordered_media_attachment_ids: [media.id]) }

      it 'uses it as the banner' do
        expect(subject['image']).to include(
          'type' => 'Image',
          'url' => end_with(media.file.url(:original, false)),
          'name' => 'Volunteers at Bethesda Terrace'
        )
      end

      context 'without a description' do
        let!(:media) { Fabricate(:media_attachment, account: account, status: parent, type: :image, description: nil) }

        it 'names the banner after the event, which Mobilizon needs' do
          expect(subject['image']).to include('name' => 'Central Park cleanup')
        end

        it 'leaves the attachment itself without a description' do
          expect(subject['attachment'].first['name']).to be_nil
        end
      end
    end
  end

  context 'with a poll that expires' do
    let!(:poll) { Fabricate(:poll, status: parent) }

    before { parent.update!(poll_id: poll.id) }

    it 'still uses `endTime` for the poll' do
      expect(subject).to include({ 'type' => 'Question', 'endTime' => poll.expires_at.iso8601 })
    end
  end
end
