class UserPolicy < ApplicationPolicy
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
