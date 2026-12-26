# Who may sign in, accounts are never deleted
class AccountsController < ApplicationController
  before_action :set_user, only: %i[revoke_access restore_access]

  def index
    authorize User
    @revoked, @active = User.order(:name).partition(&:access_revoked?)
  end

  def revoke_access
    @user.revoke_access!
    redirect_to accounts_path, notice: "#{@user.name} už nemá prístup."
  end

  def restore_access
    @user.restore_access!
    redirect_to accounts_path, notice: "#{@user.name} má znova prístup."
  end

  private

  def set_user
    @user = User.find(params[:id])
    authorize @user
  end
end
