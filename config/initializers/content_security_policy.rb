# Foreign scripts never run, even if they get into a page
Rails.application.configure do
  config.content_security_policy do |policy|
    policy.default_src :self
    policy.img_src :self, :data, :blob
    policy.script_src :self
    policy.style_src :self
    policy.object_src :none
    policy.base_uri :none
    policy.frame_ancestors :none
    # Paying redirects there
    policy.form_action :self, "https://checkout.stripe.com"
  end

  config.content_security_policy_nonce_generator = ->(_request) { SecureRandom.base64(16) }
  config.content_security_policy_nonce_directives = %w[script-src style-src]
end
