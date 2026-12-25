require "rails_helper"

RSpec.describe ConfirmPaymentJob, type: :job do
  include ActiveJob::TestHelper

  let(:reservation) { create(:reservation) }
  let!(:payment) { create(:payment, reservation: reservation, status: :verifying) }

  before { enable_stripe }

  def confirm
    described_class.perform_now(payment.provider_payment_id)
  end

  def expect_report(message)
    expect(Rails.error).to receive(:report).with(have_attributes(class: Payments::NeedsAttention, message: include(message)), any_args)
  end

  it "marks the payment as paid and emails the booker once" do
    stub_session(payment, paid_session(payment))

    expect { 2.times { confirm } }.to have_enqueued_mail(PaymentMailer, :paid).once
    expect(payment.reload).to be_paid
    expect(payment.paid_at).to be_within(5.seconds).of(Time.current)
  end

  it "confirms a payment nobody returned from" do
    payment.update!(status: :pending)
    stub_session(payment, paid_session(payment))
    confirm

    expect(reservation.reload.payment_state).to eq(:paid)
  end

  it "waits when the page is done but not paid" do
    stub_session(payment, paid_session(payment, payment_status: "unpaid"))
    confirm

    expect(payment.reload).to be_verifying
  end

  it "refuses another amount or currency and tells the admin" do
    [ { amount_total: 1 }, { currency: "czk" } ].each do |wrong|
      stub_session(payment, paid_session(payment, **wrong))
      expect_report("different amount")
      confirm
      expect(payment.reload).to be_verifying
    end
  end

  it "keeps a payment that came after cancelling and tells the admin" do
    reservation.cancel!
    stub_session(payment, paid_session(payment))
    expect_report("after its stay ended")
    confirm

    expect(payment.reload).to be_paid
  end

  it "tells the admin about a second paid payment" do
    create(:payment, :paid, reservation: reservation)
    stub_session(payment, paid_session(payment))
    expect_report("paid twice")
    confirm
  end

  it "closes an expired page, never a paid one" do
    stub_session(payment, stripe_session(id: payment.provider_payment_id, status: "expired"))
    confirm
    expect(payment.reload).to be_failed

    payment.update!(status: :paid, paid_at: Time.current)
    confirm
    expect(payment.reload).to be_paid
  end

  it "ignores an unknown session" do
    expect { described_class.perform_now("cs_test_unknown") }.not_to raise_error
  end

  it "tries again when Stripe is down" do
    stub_request(:get, /#{payment.provider_payment_id}/).to_timeout

    expect { confirm }.to have_enqueued_job(described_class)
  end

  describe "the same confirmation twice at once" do
    self.use_transactional_tests = false

    after { [ Payment, Reservation, Cabin, User ].each(&:delete_all) }

    it "pays and emails once" do
      stub_session(payment, paid_session(payment))
      session = Payments::StripeStrategy.new.find_session(payment.provider_payment_id)

      results = Array.new(4) do
        Thread.new do
          ActiveRecord::Base.connection_pool.with_connection do
            Payments::ConfirmService.new(Payment.find(payment.id), session).send(:mark_paid)
          end
        end
      end.map(&:value)

      expect(results.count(true)).to eq(1)
    end
  end
end
