require "test_helper"
require "webmock/minitest"
require "action_dispatch/system_test_case"

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_firefox do |options|
    options.binary = ENV["BOOKNOIR_FIREFOX_BINARY"] if ENV["BOOKNOIR_FIREFOX_BINARY"].present?
  end
end
