require "rails_helper"

RSpec.describe Reservations::CancelService do
  include ActiveJob::TestHelper

  let(:companion) { create(:user, :owner) }
  let(:owner) { create(:user, :owner) }
  let(:stay) { create(:reservation, companions: [ companion ]) }

  def cancel(reservation = stay, by:)
    described_class.new(reservation, by:).call
  end

  def told
    enqueued_jobs.map { |job| [ job["arguments"].second, GlobalID.find(job["arguments"].last["args"].second["_aj_globalid"]) ] }
  end

  it "tells everyone going except the one who cancelled" do
    cancel(by: owner)
    expect(told).to contain_exactly([ "cancelled", stay.user ], [ "cancelled", companion ])
  end

  it "does not write to the booker or a companion about their own click" do
    cancel(by: stay.user)
    expect(told).to eq([ [ "cancelled", companion ] ])

    clear_enqueued_jobs
    other = create(:reservation, companions: [ companion ])
    cancel(other, by: companion)
    expect(told).to eq([ [ "cancelled", other.user ] ])
  end

  it "writes once, also from an outdated page" do
    outdated = Reservation.find(stay.id)
    cancel(by: owner)

    expect { cancel(outdated, by: stay.user) }.not_to have_enqueued_mail
    expect(stay.reload).to be_cancelled
  end

  it "stays silent about blocked dates" do
    block = create(:reservation, :block)

    expect { cancel(block, by: owner) }.not_to have_enqueued_mail
    expect(block).to be_cancelled
  end

  it "cancels and reports when the queue is down" do
    allow(StayMailer).to receive(:cancelled).and_raise(RedisClient::CannotConnectError)
    expect(Rails.error).to receive(:report).with(RedisClient::CannotConnectError, any_args)

    cancel(by: owner)

    expect(stay.reload).to be_cancelled
  end
end
