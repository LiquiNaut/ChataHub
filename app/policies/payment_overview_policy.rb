# Headless, record is :payment_overview
class PaymentOverviewPolicy < ApplicationPolicy
  def show?
    user.owner? || user.admin?
  end
end
