class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  include Pundit::Authorization

  # Postgres refuses null bytes
  prepend_before_action :reject_null_bytes
  before_action :leave_session_alone, if: -> { request.headers["X-Offline-Save"] }
  before_action :authenticate_user!
  before_action :configure_permitted_parameters, if: :devise_controller?
  # Frames never render the flash
  before_action -> { flash.keep }, if: :turbo_frame_request?
  after_action :verify_authorized, unless: :devise_controller?

  rescue_from Pundit::NotAuthorizedError, with: :user_not_authorized

  helper_method :current_cabin, :overdue_stays

  private

  def reject_null_bytes
    raise ActionController::BadRequest, "Null byte in params" if params.to_unsafe_h.to_query.include?("%00")
  end

  # The message belongs to the user's page
  def leave_session_alone
    request.session_options[:skip] = true
    flash.clear
  end

  # One cabin for now, see decision log
  def current_cabin
    @current_cabin ||= Cabin.first!
  end

  def overdue_stays
    @overdue_stays ||= current_user.reservations.overdue.includes(:payments).order(:check_out).to_a
  end

  def configure_permitted_parameters
    devise_parameter_sanitizer.permit(:invite, keys: %i[name role])
    devise_parameter_sanitizer.permit(:accept_invitation, keys: %i[name phone], except: %i[email])
  end

  def user_not_authorized
    redirect_back_or_to root_path, alert: "Na toto nemáš oprávnenie."
  end

  # Skip root, keeps the signed-out notice
  def after_sign_out_path_for(_scope)
    new_user_session_path
  end
end
