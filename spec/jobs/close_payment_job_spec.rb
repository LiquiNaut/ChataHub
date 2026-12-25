require "rails_helper"

RSpec.describe ClosePaymentJob, type: :job do
  include ActiveJob::TestHelper

  let(:reservation) { create(:reservation) }
  let!(:payment) { create(:payment, reservation: reservation, provider_payment_id: "cs_test_1") }
  let(:session_url) { "#{StripeHelpers::SESSIONS_URL}/cs_test_1" }

  before { enable_stripe }

  it "runs after cancelling or a no-show, only for pending payments" do
    expect { reservation.cancel! }.to have_enqueued_job(described_class).with(payment)

    paid = create(:payment, :paid)
    expect { paid.reservation.cancel! }.not_to have_enqueued_job(described_class)
  end

  it "expires an open page" do
    stub_request(:get, session_url).to_return(stripe_session)
    expire = stub_request(:post, "#{session_url}/expire").to_return(stripe_session(status: "expired"))

    described_class.perform_now(payment)

    expect(expire).to have_been_requested
    expect(payment.reload).to be_failed
  end

  it "has a finished payment confirmed" do
    stub_request(:get, session_url).to_return(stripe_session(status: "complete"))

    expect { described_class.perform_now(payment) }.to have_enqueued_job(ConfirmPaymentJob).with("cs_test_1")
  end

  it "closes a payment that never got a page" do
    payment.update!(provider_payment_id: nil)

    described_class.perform_now(payment)

    expect(payment.reload).to be_failed
  end

  it "tries again when Stripe is down" do
    stub_request(:get, session_url).to_timeout

    expect { described_class.perform_now(payment) }.to have_enqueued_job(described_class)
  end
end
