class NotePolicy < ApplicationPolicy
  def create?
    true
  end

  # Pinning, the text never changes
  def pin?
    user.owner? || user.admin?
  end

  def destroy?
    record.user_id == user.id || pin?
  end
end
