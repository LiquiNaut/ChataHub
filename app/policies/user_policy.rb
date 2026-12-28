class UserPolicy < ApplicationPolicy
  def index?
    user.admin?
  end

  # Never your own, so an admin always remains
  def revoke_access?
    user.admin? && record != user
  end

  def restore_access?
    revoke_access?
  end

  def show?
    record == user
  end

  # Name, phone and password only
  def update?
    record == user
  end

  # Never your own, keeps the last admin
  def update_role?
    user.admin? && record != user
  end
end
