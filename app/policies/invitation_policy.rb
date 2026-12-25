# Headless, record is :invitation
class InvitationPolicy < ApplicationPolicy
  def create?
    user.owner? || user.admin?
  end

  # Nobody is invited as an admin
  def assignable_roles
    if user.admin? then %w[member owner]
    elsif user.owner? then %w[member]
    else []
    end
  end
end
