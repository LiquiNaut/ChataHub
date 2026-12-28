# == Schema Information
#
# Table name: reservations
#
#  id                           :bigint           not null, primary key
#  agreed_at                    :datetime
#  arrival_reminded_at          :datetime
#  check_in                     :date             not null
#  check_out                    :date             not null
#  extra_guests_count           :integer          default(0), not null
#  kind                         :integer          default("stay"), not null
#  note                         :text
#  overdue_reminded_at          :datetime
#  payment_reminded_at          :datetime
#  price_per_person_night_cents :integer          not null
#  status                       :integer          default("confirmed"), not null
#  total_cents                  :integer          not null
#  created_at                   :datetime         not null
#  updated_at                   :datetime         not null
#  cabin_id                     :bigint           not null
#  user_id                      :bigint           not null
#
# Indexes
#
#  index_reservations_on_cabin_id  (cabin_id)
#  index_reservations_on_user_id   (user_id)
#  reservations_no_overlap         (cabin_id, daterange(check_in, check_out)) WHERE (status <> 1) USING gist
#
# Foreign Keys
#
#  fk_rails_...  (cabin_id => cabins.id)
#  fk_rails_...  (user_id => users.id)
#
require "rails_helper"

RSpec.describe Reservation, type: :model do
  subject { build(:reservation) }

  it "has a valid factory" do
    expect(subject).to be_valid
  end

  describe "associations" do
    it { should belong_to(:user) }
    it { should belong_to(:cabin) }
  end

  describe "status" do
    it { should define_enum_for(:status).with_values(confirmed: 0, cancelled: 1, no_show: 2) }

    it "is confirmed by default" do
      expect(Reservation.new).to be_confirmed
    end
  end

  describe "validations" do
    it { should validate_presence_of(:check_in) }
    it { should validate_presence_of(:check_out) }

    it "rejects zero nights" do
      subject.check_out = subject.check_in

      expect(subject).not_to be_valid
      expect(subject.errors[:check_out]).to be_present
    end

    it "rejects check-out before check-in" do
      subject.check_out = subject.check_in - 1

      expect(subject).not_to be_valid
      expect(subject.errors[:check_out]).to be_present
    end

    it "accepts check-in today" do
      subject.check_in = Date.current
      subject.check_out = Date.current + 1

      expect(subject).to be_valid
    end

    it "rejects check-in in the past" do
      subject.check_in = Date.yesterday
      subject.check_out = Date.current + 1

      expect(subject).not_to be_valid
      expect(subject.errors[:check_in]).to be_present
    end

    it "uses the Bratislava date for today" do
      # 23:30 UTC on Jan 1 is already Jan 2 in Bratislava
      travel_to Time.utc(2027, 1, 1, 23, 30) do
        subject.check_in = Date.new(2027, 1, 1)
        subject.check_out = Date.new(2027, 1, 3)

        expect(subject).not_to be_valid
      end
    end

    it "allows updating a stay that has already started" do
      reservation = create(:reservation, check_in: Date.current, check_out: Date.current + 3)

      travel_to 2.days.from_now do
        expect(reservation.update(status: :no_show)).to be(true)
      end
    end
  end

  describe "#nights" do
    it "counts nights in the half-open range" do
      subject.check_in = Date.new(2027, 7, 1)
      subject.check_out = Date.new(2027, 7, 4)

      expect(subject.nights).to eq(3)
    end

    it "is zero without dates" do
      expect(Reservation.new.nights).to eq(0)
    end
  end

  describe "who is going" do
    let(:booker) { create(:user) }
    let(:companions) { create_list(:user, 2) }

    def stay(**attrs)
      build(:reservation, user: booker, check_in: Date.current + 1, check_out: Date.current + 4, **attrs)
    end

    it "counts only the booker by default" do
      expect(stay.persons).to eq(1)
    end

    it "counts the booker, companions and guests" do
      expect(stay(companions: companions, extra_guests_count: 3).persons).to eq(6)
    end

    it "charges for every person" do
      reservation = stay(companions: companions, extra_guests_count: 1)
      reservation.save!

      # 2.50 x 4 persons x 3 nights
      expect(reservation.reload.total_cents).to eq(3000)
      expect(reservation.companions).to match_array(companions)
    end

    it "keeps the total when the status changes" do
      reservation = stay(companions: companions)
      reservation.save!

      Reservation.find(reservation.id).cancel!

      expect(reservation.reload.total_cents).to eq(2250)
    end

    it "rejects the booker as a companion" do
      reservation = stay(companions: [ booker ])

      expect(reservation).not_to be_valid
      expect(reservation.errors[:companions]).to be_present
    end

    it "counts the same companion once" do
      reservation = stay(companion_ids: [ companions.first.id, companions.first.id.to_s ])
      reservation.save!

      expect(reservation.reload.persons).to eq(2)
      expect(reservation.total_cents).to eq(1500)
    end

    it "allows 0 to 20 guests" do
      expect(stay(extra_guests_count: 0)).to be_valid
      expect(stay(extra_guests_count: 20)).to be_valid
      [ -1, 21, nil, 1.5 ].each { |count| expect(stay(extra_guests_count: count)).not_to be_valid }
    end

    it "guards the guest count in the database" do
      reservation = stay
      reservation.save!

      expect { reservation.update_columns(extra_guests_count: -1) }.to raise_error(ActiveRecord::CheckViolation)
    end

    it "keeps a companion's account from being deleted" do
      stay(companions: companions).save!

      expect(companions.first.destroy).to be(false)
      expect(companions.first.errors).to be_present
    end
  end

  describe "block" do
    let(:cabin) { create(:cabin) }
    let!(:block) { create(:reservation, :block, cabin: cabin, check_in: Date.current + 2, check_out: Date.current + 5) }

    it "is a stay unless said otherwise" do
      expect(Reservation.new).to be_stay
      expect(build(:reservation, kind: "nonsense")).not_to be_valid
    end

    it "is free and has no people" do
      block = create(:reservation, :block, cabin: cabin, check_in: Date.current + 10, check_out: Date.current + 12,
                                           companions: [ create(:user) ], extra_guests_count: 3)

      expect(block.reload).to have_attributes(total_cents: 0, persons: 0, extra_guests_count: 0, companions: [])
    end

    it "keeps stays out, and stays keep blocks out" do
      expect(build(:reservation, cabin: cabin, check_in: Date.current + 4, check_out: Date.current + 6)).not_to be_valid

      create(:reservation, cabin: cabin, check_in: Date.current + 5, check_out: Date.current + 7)
      expect(build(:reservation, :block, cabin: cabin, check_in: Date.current + 6, check_out: Date.current + 8)).not_to be_valid
    end

    it "can be cancelled until it ends" do
      travel_to(Date.current + 4) { expect(block).to be_cancellable }
      travel_to(Date.current + 5) { expect(block).not_to be_cancellable }
    end

    it "is never a no-show" do
      travel_to(Date.current + 3) { expect(block).not_to be_no_show_markable }
    end
  end

  describe "note" do
    it "is optional, blank becomes nil" do
      expect(build(:reservation, note: "  ").note).to be_nil
    end

    it "is at most 500 characters" do
      expect(build(:reservation, note: "a" * 500)).to be_valid
      expect(build(:reservation, note: "a" * 501)).not_to be_valid
    end
  end

  describe "price" do
    let(:cabin) { create(:cabin, price_per_person_night_cents: 250) }

    it "snapshots the cabin price per person and night" do
      reservation = create(:reservation, cabin: cabin)

      expect(reservation.price_per_person_night_cents).to eq(250)
    end

    it "computes the total as price x persons x nights" do
      reservation = create(:reservation, cabin: cabin, check_in: Date.current + 1, check_out: Date.current + 4)

      expect(reservation.total_cents).to eq(750)
    end

    it "keeps the price when the cabin price changes later" do
      reservation = create(:reservation, cabin: cabin)
      cabin.update!(price_per_person_night_cents: 400)

      expect(reservation.reload.price_per_person_night_cents).to eq(250)
      expect(reservation.total_cents).to eq(500)
    end

    it "ignores a price sent from outside" do
      reservation = create(:reservation, cabin: cabin, price_per_person_night_cents: 1, total_cents: 1)

      expect(reservation.total_cents).to eq(500)
    end
  end

  describe "overlapping stays" do
    let(:cabin) { create(:cabin) }
    let!(:existing) { create(:reservation, cabin: cabin, check_in: Date.current + 10, check_out: Date.current + 13) }

    def stay(from, to, **attrs)
      build(:reservation, cabin: cabin, check_in: Date.current + from, check_out: Date.current + to, **attrs)
    end

    it "rejects a stay that overlaps an existing one" do
      reservation = stay(11, 14)

      expect(reservation).not_to be_valid
      expect(reservation.errors[:base]).to include("Termín je už obsadený")
    end

    it "rejects a stay inside an existing one" do
      expect(stay(11, 12)).not_to be_valid
    end

    it "allows check-in on the previous check-out day" do
      expect(stay(13, 15)).to be_valid
    end

    it "allows check-out on the next check-in day" do
      expect(stay(8, 10)).to be_valid
    end

    it "frees the dates when the existing stay is cancelled" do
      existing.cancelled!

      expect(stay(10, 13)).to be_valid
    end

    it "keeps the dates taken by a no-show" do
      existing.update!(status: :no_show)

      expect(stay(10, 13)).not_to be_valid
    end

    it "ignores stays in another cabin" do
      expect(build(:reservation, check_in: Date.current + 10, check_out: Date.current + 13)).to be_valid
    end

    it "does not collide with itself on update" do
      expect(existing.update(check_out: Date.current + 14)).to be(true)
    end

    context "when only the database catches the overlap" do
      before { allow_any_instance_of(Reservation).to receive(:dates_available) }

      it "save returns false with the same message" do
        reservation = stay(11, 14)

        expect(reservation.save).to be(false)
        expect(reservation.errors[:base]).to include("Termín je už obsadený")
      end

      it "save! raises RecordInvalid" do
        expect { stay(11, 14).save! }.to raise_error(ActiveRecord::RecordInvalid, /Termín je už obsadený/)
      end

      it "allows an overlap with a cancelled stay" do
        existing.cancelled!

        expect(stay(10, 13).save).to be(true)
      end
    end
  end

  describe "concurrent bookings" do
    self.use_transactional_tests = false

    after { [ Reservation, Cabin, User ].each(&:delete_all) }

    it "lets only one of two simultaneous bookings through" do
      cabin = create(:cabin)
      users = create_list(:user, 2)
      allow_any_instance_of(Reservation).to receive(:dates_available)
      barrier = Concurrent::CyclicBarrier.new(2)

      results = users.map do |user|
        Thread.new do
          ActiveRecord::Base.connection_pool.with_connection do
            reservation = build(:reservation, user: user, cabin: cabin,
              check_in: Date.current + 5, check_out: Date.current + 8)
            barrier.wait
            reservation.save
          end
        end
      end.map(&:value)

      expect(results).to contain_exactly(true, false)
      expect(Reservation.count).to eq(1)
    end
  end

  describe "cancelling" do
    let!(:reservation) { create(:reservation, check_in: Date.current + 2, check_out: Date.current + 4) }

    it "is possible before check-in" do
      expect(reservation).to be_cancellable
    end

    it "is possible on the check-in day" do
      travel_to(Date.current + 2) { expect(reservation).to be_cancellable }
    end

    it "is not possible after the check-in day" do
      travel_to(Date.current + 3) { expect(reservation).not_to be_cancellable }
    end

    it "is not possible for a no-show" do
      reservation.update!(status: :no_show)

      expect(reservation).not_to be_cancellable
    end

    it "cancels the reservation" do
      reservation.cancel!

      expect(reservation.reload).to be_cancelled
    end

    it "is idempotent" do
      reservation.cancel!

      expect { reservation.cancel! }.not_to raise_error
      expect(reservation.reload).to be_cancelled
    end
  end

  describe "marking a no-show" do
    let!(:reservation) { create(:reservation, check_in: Date.current + 2, check_out: Date.current + 4) }

    it "is not possible until the check-in day, inclusive" do
      expect(reservation).not_to be_no_show_markable
      travel_to(Date.current + 2) { expect(reservation).not_to be_no_show_markable }
    end

    it "is possible from the day after check-in" do
      travel_to(Date.current + 3) { expect(reservation).to be_no_show_markable }
    end

    it "is possible on the due date" do
      travel_to(reservation.due_on) { expect(reservation).to be_no_show_markable }
    end

    it "is not possible after the due date" do
      travel_to(reservation.due_on + 1) { expect(reservation).not_to be_no_show_markable }
    end

    it "is not possible for a cancelled reservation" do
      reservation.cancel!

      travel_to(Date.current + 3) { expect(reservation).not_to be_no_show_markable }
    end

    it "marks the reservation and keeps the dates taken" do
      travel_to(Date.current + 3) { reservation.mark_no_show! }

      expect(reservation.reload).to be_no_show
      expect(build(:reservation, cabin: reservation.cabin, check_in: reservation.check_in,
                                 check_out: reservation.check_out)).not_to be_valid
    end

    it "is idempotent" do
      travel_to(Date.current + 3) do
        reservation.mark_no_show!

        expect { reservation.mark_no_show! }.not_to raise_error
      end
      expect(reservation.reload).to be_no_show
    end
  end

  describe "#due_on" do
    it "is 7 days after check-out" do
      reservation = build(:reservation, check_in: Date.new(2027, 7, 1), check_out: Date.new(2027, 7, 4))

      expect(reservation.due_on).to eq(Date.new(2027, 7, 11))
    end
  end

  describe "#payment_state" do
    before { enable_stripe }

    let(:reservation) { create(:reservation, check_in: Date.current + 1, check_out: Date.current + 3) }

    it "is unpaid until the due date, that day included" do
      expect(reservation.payment_state).to eq(:unpaid)
      travel_to(reservation.due_on) { expect(reservation.payment_state).to eq(:unpaid) }
    end

    it "is overdue the day after the due date" do
      travel_to(reservation.due_on + 1) { expect(reservation.payment_state).to eq(:overdue) }
    end

    it "is paid only by a paid payment" do
      create(:payment, reservation: reservation)
      create(:payment, reservation: reservation, status: :failed)
      expect(reservation.reload.payment_state).to eq(:unpaid)

      create(:payment, :paid, reservation: reservation)
      travel_to(reservation.due_on + 1) { expect(reservation.reload.payment_state).to eq(:paid) }
    end

    it "is empty when nothing is owed" do
      expect(create(:reservation, status: :cancelled).payment_state).to be_nil
      expect(create(:reservation, status: :no_show).payment_state).to be_nil
      expect(create(:reservation, :block).payment_state).to be_nil
      expect(build(:reservation, cabin: build(:cabin, price_per_person_night_cents: 0)).tap(&:validate).payment_state).to be_nil
    end

    it "is being verified, not owed, once Stripe took the money" do
      create(:payment, reservation: reservation, status: :verifying)

      travel_to(reservation.due_on + 1) do
        expect(reservation.reload.payment_state).to eq(:verifying)
        expect(reservation).not_to be_payable
      end
    end

    it "stays paid after cancelling" do
      create(:payment, :paid, reservation: reservation)
      reservation.cancel!

      expect(reservation.reload.payment_state).to eq(:paid)
    end

    it "keeps a reservation with payments from being deleted" do
      create(:payment, reservation: reservation)

      expect(reservation.reload.destroy).to be(false)
    end
  end

  describe "length and distance" do
    let(:check_in) { Date.current + 1 }

    it "allows a stay of at most 30 nights" do
      expect(build(:reservation, check_in:, check_out: check_in + 30)).to be_valid

      long = build(:reservation, check_in:, check_out: check_in + 31)
      expect(long).not_to be_valid
      expect(long.errors.full_messages).to eq([ "Odchod môže byť najviac 30 nocí po príchode" ])
    end

    it "lets a block be longer" do
      expect(build(:reservation, :block, check_in:, check_out: check_in + 200)).to be_valid
    end

    it "refuses dates more than two years ahead" do
      limit = 2.years.from_now.to_date
      expect(build(:reservation, :block, check_in:, check_out: limit)).to be_valid

      [ limit + 1, Date.new(99_999_999, 1, 1) ].each do |check_out|
        block = build(:reservation, :block, check_in:, check_out:)
        expect(block).not_to be_valid
        expect(block.errors.details[:check_out]).to eq([ { error: :too_far } ])
      end
    end

    it "still cancels an older longer stay" do
      stay = create(:reservation, check_in:, check_out: check_in + 2)
      stay.update_columns(check_out: check_in + 60)

      expect { stay.reload.cancel! }.to change { stay.reload.status }.to("cancelled")
    end
  end

  describe "overdue payment" do
    before { enable_stripe }

    let(:booker) { create(:user, :owner) }
    let!(:debt) { create(:reservation, user: booker, check_in: Date.current, check_out: Date.current + 2) }

    def after_due_date(days = 1, &)
      travel_to(debt.due_on + days, &)
    end

    it "blocks a new stay the day after the due date" do
      after_due_date(0) { expect(build(:reservation, user: booker)).to be_valid }

      after_due_date do
        stay = build(:reservation, user: booker)
        expect(stay).not_to be_valid
        expect(stay.errors.details[:base]).to include(error: :overdue_payment)
      end
    end

    it "does not block companions, others or blocking dates" do
      debt.update!(companions: [ companion = create(:user) ])

      after_due_date do
        expect(build(:reservation, user: companion)).to be_valid
        expect(build(:reservation, companions: [ booker ])).to be_valid
        expect(build(:reservation, :block, user: booker)).to be_valid
      end
    end

    it "ends with paying, already while verifying" do
      payment = create(:payment, reservation: debt)
      after_due_date { expect(build(:reservation, user: booker)).not_to be_valid }

      payment.update!(status: :verifying)
      after_due_date { expect(build(:reservation, user: booker)).to be_valid }
    end

    it "keeps existing stays valid and cancellable" do
      upcoming = create(:reservation, user: booker, check_in: Date.current + 30)

      after_due_date do
        expect(upcoming.reload).to be_valid
        upcoming.cancel!
        expect(upcoming).to be_cancelled
      end
    end

    it "agrees with the payment state" do
      create(:payment, :paid, reservation: create(:reservation, check_in: Date.current + 2))
      create(:reservation, status: :cancelled, check_in: Date.current)
      create(:reservation, status: :no_show, check_in: Date.current + 4)
      create(:reservation, :block, check_in: Date.current + 6)

      [ 0, 1, 40 ].each do |days|
        after_due_date(days) do
          expect(described_class.overdue).to match_array(described_class.all.select { |stay| stay.payment_state == :overdue })
        end
      end
    end
  end

  describe "with payments off" do
    let(:booker) { create(:user) }
    let!(:stay) { create(:reservation, user: booker, check_in: Date.current, check_out: Date.current + 2) }

    it "owes nothing and never blocks booking" do
      travel_to(stay.due_on + 30) do
        expect(stay.payment_state).to be_nil
        expect([ *described_class.unpaid, *described_class.awaiting_payment, *described_class.overdue ]).to be_empty
        expect(build(:reservation, user: booker)).to be_valid
      end
    end

    it "still shows a stay paid before" do
      create(:payment, :paid, reservation: stay)

      expect(stay.reload.payment_state).to eq(:paid)
    end

    it "does not turn older stays into debts once payments start" do
      later = create(:reservation, check_in: stay.check_out, check_out: stay.check_out + 1)
      enable_stripe
      allow(Rails.configuration.x).to receive(:payments_since).and_return(later.check_out)

      travel_to(later.due_on + 1) do
        expect(described_class.overdue).to eq([ later ])
        expect([ stay, later ].map(&:payment_state)).to eq([ nil, :overdue ])
      end
    end
  end

  describe "upcoming and past" do
    let!(:ongoing) { create(:reservation, check_in: Date.current, check_out: Date.current + 2) }
    let!(:later) { create(:reservation, check_in: Date.current + 10, check_out: Date.current + 12) }
    let!(:sooner) { create(:reservation, check_in: Date.current + 5, check_out: Date.current + 7) }
    let!(:finished) { travel_to(Date.current - 30) { create(:reservation, check_in: Date.current, check_out: Date.current + 2) } }
    let!(:older) { travel_to(Date.current - 60) { create(:reservation, check_in: Date.current, check_out: Date.current + 2) } }

    it "lists stays that have not ended, soonest first" do
      expect(Reservation.upcoming).to eq([ ongoing, sooner, later ])
    end

    it "lists ended stays, latest first" do
      expect(Reservation.past).to eq([ finished, older ])
    end
  end

  describe "database" do
    it { should have_db_column(:check_in).of_type(:date).with_options(null: false) }
    it { should have_db_column(:check_out).of_type(:date).with_options(null: false) }
    it { should have_db_column(:status).of_type(:integer).with_options(null: false, default: "confirmed") }
    it { should have_db_column(:price_per_person_night_cents).of_type(:integer).with_options(null: false) }
    it { should have_db_column(:total_cents).of_type(:integer).with_options(null: false) }
    it { should have_db_index(:user_id) }
    it { should have_db_index(:cabin_id) }

    it "enforces at least one night with a check constraint" do
      reservation = create(:reservation)

      expect { reservation.update_column(:check_out, reservation.check_in) }
        .to raise_error(ActiveRecord::StatementInvalid, /check_out_after_check_in/)
    end

    it "rejects overlapping stays with an exclusion constraint" do
      reservation = create(:reservation)
      copy = reservation.attributes.except("agreed", "id", "created_at", "updated_at")

      expect { Reservation.insert!(copy) }.to raise_error(ActiveRecord::ExclusionViolation, /reservations_no_overlap/)
    end
  end
end
