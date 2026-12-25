# Headless, record is :error
class ErrorPolicy < ApplicationPolicy
  def index?
    user.admin?
  end

  def show?
    index?
  end

  def resolve?
    index?
  end

  def resolve_selected?
    index?
  end
end
