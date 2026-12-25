# Signed-in change, forgotten ones go through Devise
class PasswordsController < ApplicationController
  include Devise::Controllers::Rememberable

  before_action :set_user
  # A borrowed phone must not guess it
  rate_limit to: 5, within: 15.minutes, only: :update, by: -> { current_user.id }, with: -> { render_rate_limited }

  def edit
  end

  def update
    remembered = remember_me_is_active?(@user)

    if @user.change_password(params.expect(user: %i[current_password password password_confirmation]))
      # Other devices are signed out
      bypass_sign_in(@user)
      remember_me(@user) if remembered
      redirect_to profile_path, notice: "Heslo je zmenené."
    else
      render :edit, status: :unprocessable_content
    end
  end

  private

  def set_user
    @user = User.find(current_user.id)
    authorize @user, :update?
  end

  def render_rate_limited
    flash.now[:alert] = AuthRateLimited::MESSAGE
    render :edit, status: :too_many_requests
  end
end
