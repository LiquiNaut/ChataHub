class ProfilesController < ApplicationController
  before_action :set_user, only: %i[edit update]

  def show
    authorize current_user
  end

  def edit
  end

  def update
    if @user.update(params.expect(user: %i[name phone]))
      redirect_to profile_path, notice: "Údaje sú uložené."
    else
      render :edit, status: :unprocessable_content
    end
  end

  private

  # A copy, the header keeps saved values
  def set_user
    @user = User.find(current_user.id)
    authorize @user
  end
end
