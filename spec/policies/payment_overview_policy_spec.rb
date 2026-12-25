require "rails_helper"

RSpec.describe PaymentOverviewPolicy do
  subject { described_class }

  permissions :show? do
    it "lets owners and admins see who owes" do
      expect(subject).to permit(build_stubbed(:user, :owner), :payment_overview)
      expect(subject).to permit(build_stubbed(:user, :admin), :payment_overview)
    end

    it "denies members" do
      expect(subject).not_to permit(build_stubbed(:user), :payment_overview)
    end
  end
end
