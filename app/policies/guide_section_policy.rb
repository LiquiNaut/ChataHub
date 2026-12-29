class GuideSectionPolicy < ApplicationPolicy
  def index?
    true
  end

  def create?
    user.owner? || user.admin?
  end

  def update?
    create?
  end

  def destroy?
    create?
  end
end
