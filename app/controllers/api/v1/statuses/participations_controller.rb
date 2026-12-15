# frozen_string_literal: true

class Api::V1::Statuses::ParticipationsController < Api::V1::Statuses::BaseController
  before_action -> { doorkeeper_authorize! :write, :'write:statuses' }
  before_action :require_user!
  before_action :require_outgoing_events!
  before_action :require_event!

  def create
    ParticipateService.new.call(current_account, @status)
    render_status
  end

  def destroy
    UnparticipateService.new.call(current_account, @status)
    render_status
  end

  private

  def render_status
    @status.event.reload
    render json: @status, serializer: REST::StatusSerializer
  end

  def require_event!
    not_found unless @status.with_event?
  end

  def require_outgoing_events!
    not_found unless Mastodon::Feature.outgoing_events_enabled?
  end
end
