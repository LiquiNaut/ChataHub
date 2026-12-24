class ReservationPolicy < ApplicationPolicy
  def index?
    true
  end

  def create?
    true
  end

  # Cancelled again is a no-op
  def cancel?
    (mine? || user.owner? || user.admin?) && (record.cancelled? || record.cancellable?)
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      scope.where(user: user)
    end
  end

  private

  def mine?
    record.user_id == user.id
  end
end
