class SupplyItemPolicy < ApplicationPolicy
  def create?
    true
  end

  # Whoever brings it ticks it
  def update?
    true
  end

  def destroy?
    record.user_id == user.id || user.owner? || user.admin?
  end
end
