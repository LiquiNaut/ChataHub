# == Schema Information
#
# Table name: payments
#
#  id                  :bigint           not null, primary key
#  amount_cents        :integer          not null
#  paid_at             :datetime
#  provider            :string           not null
#  status              :integer          default("pending"), not null
#  created_at          :datetime         not null
#  updated_at          :datetime         not null
#  provider_payment_id :string
#  reservation_id      :bigint           not null
#
# Indexes
#
#  index_payments_on_provider_and_provider_payment_id  (provider,provider_payment_id) UNIQUE
#  index_payments_on_reservation_id                    (reservation_id)
#  index_payments_one_open_per_reservation             (reservation_id) UNIQUE WHERE (status = ANY (ARRAY[0, 3]))
#  index_payments_one_paid_per_reservation             (reservation_id) UNIQUE WHERE (status = 1)
#
# Foreign Keys
#
#  fk_rails_...  (reservation_id => reservations.id)
#
require "rails_helper"

RSpec.describe Payment, type: :model do
  subject(:payment) { build(:payment, reservation: reservation) }

  let(:reservation) { create(:reservation) }

  it { should be_valid }
  it { should belong_to(:reservation) }
  it { should define_enum_for(:status).with_values(pending: 0, paid: 1, failed: 2, verifying: 3) }
  it { should validate_numericality_of(:amount_cents).only_integer.is_greater_than(0) }

  it "is pending by default" do
    expect(Payment.new).to be_pending
  end

  it "rejects an unknown provider" do
    payment.provider = "cash"

    expect(payment).not_to be_valid
  end

  it "has a paid time only when paid" do
    expect(build(:payment, :paid, reservation: reservation)).to be_valid
    expect(build(:payment, :paid, reservation: reservation, paid_at: nil)).not_to be_valid
    expect(build(:payment, reservation: reservation, paid_at: Time.current)).not_to be_valid
  end

  describe "database" do
    it "allows one paid payment per reservation" do
      create(:payment, :paid, reservation: reservation)

      expect { create(:payment, :paid, reservation: reservation) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "allows more unpaid attempts" do
      create(:payment, reservation: reservation, status: :failed)
      create(:payment, reservation: reservation)

      expect { create(:payment, :paid, reservation: reservation) }.to change(described_class, :count).by(1)
    end

    it "allows one open payment per reservation" do
      create(:payment, reservation: reservation, status: :verifying)

      expect { create(:payment, reservation: reservation) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "keeps the provider's payment ID unique" do
      create(:payment, reservation: reservation, provider_payment_id: "cs_test_same", status: :failed)

      expect { create(:payment, reservation: reservation, provider_payment_id: "cs_test_same") }
        .to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "rejects a paid payment without a time" do
      payment.save!

      expect { payment.update_columns(status: :paid) }.to raise_error(ActiveRecord::CheckViolation)
    end
  end
end
