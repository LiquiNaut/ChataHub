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

  permissions :create? do
    it "lets only owners and admins block dates" do
      block = build(:reservation, :block)

      expect(subject).not_to permit(booker, block)
      [ owner, admin ].each { |user| expect(subject).to permit(user, block) }
    end
  end

  describe "blocked dates" do
    let(:block) { create(:reservation, :block, user: owner, check_in: Date.current + 2, check_out: Date.current + 5) }

    it "can be cancelled by any owner or admin, not by members" do
      travel_to(Date.current + 3) do
        [ owner, create(:user, :owner), admin ].each { |user| expect(described_class.new(user, block)).to be_cancel }
        expect(described_class.new(booker, block)).not_to be_cancel
      end
    end

    it "cannot be cancelled by someone who is no longer an owner" do
      block.user.update!(role: :member)

      expect(described_class.new(block.user, block)).not_to be_cancel
    end
  end

  permissions :show? do
    it "lets everyone see a stay" do
      [ booker, other_member, owner, admin ].each { |user| expect(subject).to permit(user, reservation) }
    end

    it "shows a cancelled stay only to its booker, owners and admins" do
      reservation.cancel!

      [ booker, owner, admin ].each { |user| expect(subject).to permit(user, reservation) }
      expect(subject).not_to permit(other_member, reservation)
    end
  end

  permissions :pay? do
    before { enable_stripe }

    it "lets only the booker pay, not even an admin" do
      expect(subject).to permit(booker, reservation)
      [ other_member, owner, admin ].each { |user| expect(subject).not_to permit(user, reservation) }
    end

    it "refuses paid and cancelled stays" do
      create(:payment, :paid, reservation: reservation)
      cancelled = create(:reservation, user: booker, status: :cancelled)

      expect(subject).not_to permit(booker, reservation.reload)
      expect(subject).not_to permit(booker, cancelled)
    end
  end

  permissions :payment_state? do
    it "is visible to the booker, owners and admins" do
      [ booker, owner, admin ].each { |user| expect(subject).to permit(user, reservation) }
    end

    it "is hidden from companions and other members" do
      reservation.update!(companions: [ other_member ])

      expect(subject).not_to permit(other_member, reservation)
      expect(subject).not_to permit(create(:user), reservation)
    end

    it "does not apply to blocks" do
      block = create(:reservation, :block, user: owner, check_in: Date.current + 6, check_out: Date.current + 8)

      expect(subject).not_to permit(owner, block)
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

  permissions :no_show? do
    it "lets the booker mark a no-show after the check-in day" do
      travel_to(Date.current + 3) { expect(subject).to permit(booker, reservation) }
    end

    it "denies it until the check-in day, inclusive" do
      travel_to(Date.current + 2) { expect(subject).not_to permit(booker, reservation) }
    end

    it "denies it after the due date" do
      travel_to(reservation.due_on + 1) { expect(subject).not_to permit(booker, reservation) }
    end

    it "denies everyone else, owners and admins included" do
      travel_to(Date.current + 3) do
        [ other_member, owner, admin ].each { |user| expect(subject).not_to permit(user, reservation) }
      end
    end

    it "denies it for a cancelled reservation" do
      reservation.cancel!

      travel_to(Date.current + 3) { expect(subject).not_to permit(booker, reservation) }
    end

    it "allows marking an already marked no-show again" do
      travel_to(Date.current + 3) { reservation.mark_no_show! }

      travel_to(reservation.due_on + 1) { expect(subject).to permit(booker, reservation) }
    end
  end

  describe "scope" do
    it "returns only the user's own reservations" do
      create(:reservation, user: other_member)

      expect(described_class::Scope.new(booker, Reservation).resolve).to eq([ reservation ])
    end
  end
end
