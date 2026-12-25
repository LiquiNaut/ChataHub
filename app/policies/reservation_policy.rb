class ReservationPolicy < ApplicationPolicy
  def index?
    true
  end

  def create?
    !record.try(:block?) || block?
  end

  # Blocking dates, needs no record
  def block?
    user.owner? || user.admin?
  end

  # Cancelled stays are private
  def show?
    !record.cancelled? || mine? || block?
  end

  # Only the booker, never on behalf
  def pay?
    mine? && record.payable?
  end

  def show_payment?
    mine? && record.stay?
  end

  # Hidden from companions and other members
  def payment_state?
    record.stay? && (mine? || block?)
  end

  # Cancelled again is a no-op
  def cancel?
    ((mine? && record.stay?) || block?) && (record.cancelled? || record.cancellable?)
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
