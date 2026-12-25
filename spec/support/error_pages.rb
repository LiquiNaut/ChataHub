# Tag :error_pages shows public/*.html, as in production
RSpec.configure do |config|
  config.around(:each, :error_pages) do |example|
    env = Rails.application.env_config
    original = env.slice("action_dispatch.show_detailed_exceptions", "action_dispatch.show_exceptions")
    env.merge!("action_dispatch.show_detailed_exceptions" => false, "action_dispatch.show_exceptions" => :all)
    example.run
  ensure
    env.merge!(original)
  end
end
