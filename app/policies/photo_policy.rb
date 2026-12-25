class PhotoPolicy < ApplicationPolicy
  def index?
    true
  end

  def show?
    true
  end

  def create?
    true
  end

  def destroy?
    record.user_id == user.id || user.owner? || user.admin?
  end
end
