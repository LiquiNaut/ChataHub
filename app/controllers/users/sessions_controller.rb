module Users
  class SessionsController < Devise::SessionsController
    include AuthRateLimited

    rate_limit to: 10, within: 3.minutes, only: :create, with: -> { render_rate_limited }
    rate_limit to: 20, within: 1.hour, only: :create, name: "account", by: -> { account_key }, with: -> { render_rate_limited }
  end
end
