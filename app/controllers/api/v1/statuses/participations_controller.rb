# frozen_string_literal: true

class Api::V1::Statuses::ParticipationsController < Api::V1::Statuses::BaseController
  before_action -> { doorkeeper_authorize! :write, :'write:statuses' }
  before_action :require_user!
  before_action :require_outgoing_events!
  skip_before_action :set_status, only: :destroy
  before_action :set_participated_status, only: :destroy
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

  # Like unfavouriting, this works on posts that are no longer visible
  def set_participated_status
    @status = Status.find(params[:status_id])
    authorize @status, :show? unless @status.event&.participating?(current_account)
  rescue ActiveRecord::RecordNotFound, Mastodon::NotPermittedError
    not_found
  end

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
