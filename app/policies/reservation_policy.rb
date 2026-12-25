class ReservationPolicy < ApplicationPolicy
  def index?
    true
  end

  def create?
    true
  end

  # Cancelled stays are private
  def show?
    !record.cancelled? || mine?
  end

  # Cancelled again is a no-op
  def cancel?
    (mine? || user.owner? || user.admin?) && (record.cancelled? || record.cancellable?)
  end

  # Only the booker, repeat is a no-op
  def no_show?
    mine? && (record.no_show? || record.no_show_markable?)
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
