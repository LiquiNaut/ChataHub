class CallContactPolicy < ApplicationPolicy
  def index?
    user.owner? || user.admin?
  end
end
