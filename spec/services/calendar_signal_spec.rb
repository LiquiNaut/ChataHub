require "rails_helper"

RSpec.describe CalendarSignal do
  let(:stay) { create(:reservation) }

  def signals(count)
    have_broadcasted_to(described_class::STREAM).from_channel(Turbo::StreamsChannel).exactly(count).times
  end

  it "goes out when a stay appears, is cancelled or missed" do
    expect { stay }.to signals(1)
    expect { stay.cancel! }.to signals(1)
    expect { stay.cancel! }.not_to signals(1)
    expect { create(:reservation, :block) }.to signals(1)
  end

  it "says nothing about other changes and carries no data" do
    stay
    expect { stay.update!(note: "Tajná poznámka") }.not_to signals(1)
    expect { stay.cancel! }.to(have_broadcasted_to("calendar").from_channel(Turbo::StreamsChannel).with { |html|
      expect(html).to include('action="reload_frame"', 'target="calendar"')
      expect(html).not_to include(stay.user.name, stay.check_in.iso8601)
    })
  end

  it "names the request, so its own tab stays as it is" do
    stay
    expect { Turbo.with_request_id("abc") { stay.cancel! } }.to(
      have_broadcasted_to("calendar").from_channel(Turbo::StreamsChannel).with { |html| expect(html).to include('request-id="abc"') }
    )
  end

  it "never breaks a booking when Redis is down" do
    allow(ActionCable.server).to receive(:broadcast).and_raise(Redis::CannotConnectError)
    expect(Rails.error).to receive(:report).with(Redis::CannotConnectError, any_args)

    expect(stay).to be_persisted
  end
end
