require "rails_helper"

RSpec.describe ReservationPolicy do
  subject { described_class }

  let(:booker) { create(:user) }
  let(:other_member) { create(:user) }
  let(:owner) { create(:user, :owner) }
  let(:admin) { create(:user, :admin) }
  let!(:reservation) { create(:reservation, user: booker, check_in: Date.current + 2, check_out: Date.current + 4) }

  permissions :index?, :new?, :create? do
    it "lets every user see their reservations and book" do
      [ booker, owner, admin ].each { |user| expect(subject).to permit(user, Reservation) }
    end
  end

  permissions :cancel? do
    it "lets the booker cancel" do
      expect(subject).to permit(booker, reservation)
    end

    it "denies another member" do
      expect(subject).not_to permit(other_member, reservation)
    end

    it "lets owners and admins cancel anyone's reservation" do
      expect(subject).to permit(owner, reservation)
      expect(subject).to permit(admin, reservation)
    end

    it "denies everyone after the check-in day" do
      travel_to(Date.current + 3) do
        [ booker, owner, admin ].each { |user| expect(subject).not_to permit(user, reservation) }
      end
    end

    it "allows cancelling an already cancelled reservation again" do
      reservation.cancel!

      expect(subject).to permit(booker, reservation)
    end
  end

  describe "scope" do
    it "returns only the user's own reservations" do
      create(:reservation, user: other_member)

      expect(described_class::Scope.new(booker, Reservation).resolve).to eq([ reservation ])
    end
  end
end
