require "socket"
require "capybara/selenium/driver"

# Docker uses the selenium service, CI its own Chrome
module SystemTests
  DESKTOP = [ 1400, 900 ].freeze
  PHONE = [ 390, 844 ].freeze
  # Fixed, Chrome has to trust it
  SERVER_PORT = 3999

  def self.driver_options
    return {} unless ENV["SELENIUM_URL"]

    { browser: :remote, url: ENV["SELENIUM_URL"] }
  end

  # Not the "app" hostname, Chrome forces HTTPS there
  def self.serve_to_other_containers
    return unless ENV["SELENIUM_URL"]

    Capybara.server_host = "0.0.0.0"
    Capybara.server_port = SERVER_PORT
    Capybara.app_host = "http://#{IPSocket.getaddress(Socket.gethostname)}"
    Capybara.always_include_port = true
  end

  def self.origin
    "#{Capybara.app_host || "http://127.0.0.1"}:#{Capybara.current_session.server.port}"
  end

  # Chrome 159 rejects the "*" origin from Capybara 3.40
  module ResetOneOrigin
    def execute_cdp(command, params = {})
      if params[:origin] == "*"
        params = params.merge(origin: SystemTests.origin, storageTypes: "#{params[:storageTypes]},service_workers,cache_storage")
      end
      super
    end
  end

  # Chrome reports some stale nodes as unknown errors
  module RetryUnknownError
    def invalid_element_errors
      super | [ Selenium::WebDriver::Error::UnknownError ]
    end
  end

  def visit_calendar(month)
    visit calendar_path(month: month.strftime("%Y-%m"))
    wait_for_controller "stay-picker"
  end

  # Clicks before Stimulus connects are lost
  def wait_for_controller(name)
    page.document.synchronize do
      connected = page.evaluate_script("!!window.Stimulus && Stimulus.controllers.some((c) => c.identifier === '#{name}')")
      raise Capybara::ElementNotFound, "#{name} is not connected" unless connected
    end
  end

  def pick(date)
    find("[data-date='#{date.iso8601}']").click
  end

  # Cuts the connection for the worker too
  def go_offline
    allow(Rails.application).to receive(:call) do |env|
      env["rack.hijack"].call.close
      [ 200, {}, [] ]
    end
  end

  def go_online
    allow(Rails.application).to receive(:call).and_call_original
  end

  # Paths kept for reading offline
  def saved_pages
    page.evaluate_async_script(<<~JS)
      const done = arguments[0]
      caches.open("chatahub-pages-v2").then((cache) => cache.keys()).then((keys) => done(keys.map((key) => new URL(key.url).pathname + new URL(key.url).search)))
    JS
  end

  def wait_for_saved(path)
    page.document.synchronize(10) { raise Capybara::ElementNotFound, "#{path} is not saved" unless saved_pages.include?(path) }
  end

  # Background requests finished
  def wait_for_main_pages
    page.evaluate_script("document.querySelector('meta[name=offline-pages]').content").split.each { |path| wait_for_saved path }
  end

  def use_phone
    page.current_window.resize_to(*PHONE)
  end
end

SystemTests.serve_to_other_containers
Capybara::Selenium::Driver::ChromeDriver.prepend SystemTests::ResetOneOrigin
Capybara::Selenium::Driver.prepend SystemTests::RetryUnknownError
Capybara.enable_aria_label = true
# Two requests can take over 2 seconds
Capybara.default_max_wait_time = 5

RSpec.configure do |config|
  config.include SystemTests, type: :system
  config.include Devise::Test::IntegrationHelpers, type: :system

  config.before(type: :system) do
    driven_by :selenium, using: :headless_chrome, screen_size: SystemTests::DESKTOP, options: SystemTests.driver_options do |chrome|
      # Service workers need HTTPS or localhost
      chrome.add_argument("--unsafely-treat-insecure-origin-as-secure=#{Capybara.app_host}:#{SystemTests::SERVER_PORT}") if ENV["SELENIUM_URL"]
    end
    page.current_window.resize_to(*SystemTests::DESKTOP)
  end
end
