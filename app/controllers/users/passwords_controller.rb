module Users
  class PasswordsController < Devise::PasswordsController
    include AuthRateLimited

    rate_limit to: 5, within: 15.minutes, only: :create, with: -> { render_rate_limited }
    rate_limit to: 5, within: 1.hour, only: :create, name: "account", by: -> { account_key }, with: -> { render_rate_limited }
  end
end
