class CallContactPolicy < ApplicationPolicy
  def index?
    user.owner? || user.admin?
  end

  def create?
    index?
  end

  def destroy?
    index?
  end
end
