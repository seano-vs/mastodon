# frozen_string_literal: true

require 'rails_helper'

RSpec.describe EventParticipation do
  let(:event) { Fabricate(:event) }

  it 'gives RSVPs of local accounts their own Join ID' do
    participation = event.participations.create!(account: Fabricate(:account))

    expect(participation.uri).to start_with(ActivityPub::TagManager.instance.root_url)
  end

  it 'keeps the Join ID of remote accounts' do
    participation = event.participations.create!(account: Fabricate(:account, domain: 'example.com'), uri: 'https://example.com/joins/1')

    expect(participation.uri).to eq 'https://example.com/joins/1'
  end

  it 'counts each account once' do
    account = Fabricate(:account)
    event.participations.create!(account: account)

    expect(event.participations.build(account: account)).to_not be_valid
  end
end
