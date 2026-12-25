require "rails_helper"

RSpec.describe MailDeliveryJob, type: :job do
  include ActiveJob::TestHelper

  let(:user) { create(:user) }

  it "is used by Devise emails" do
    expect { user.send_reset_password_instructions }.to have_enqueued_job(described_class).once
  end

  it "keeps the token out of the log" do
    log = StringIO.new
    allow(ActiveJob::Base).to receive(:logger).and_return(ActiveSupport::Logger.new(log))

    token = perform_enqueued_jobs { user.send_reset_password_instructions }

    expect(log.string).to include("MailDeliveryJob")
    expect(log.string).not_to include(token)
  end

  it "sends nothing when the transaction rolls back" do
    expect {
      User.transaction do
        user.send_reset_password_instructions
        raise ActiveRecord::Rollback
      end
    }.not_to have_enqueued_job
  end

  it "is discarded when the user is gone" do
    user.send_reset_password_instructions
    user.destroy!

    expect { perform_enqueued_jobs }.not_to change { ActionMailer::Base.deliveries.size }
  end
end
