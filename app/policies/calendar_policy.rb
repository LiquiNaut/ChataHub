# Everyone sees who is at the cabin
class CalendarPolicy < ApplicationPolicy
  def show?
    true
  end
end
