require "test_helper"
require "webmock/minitest"
require "action_dispatch/system_test_case"

class RegistrationSystemTest < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_firefox

  test "sign in, review openBD metadata and save edited title with its source" do
    WebMock.disable_net_connect!(allow_localhost: true)
    User.create!(email_address: "reader@example.test", password: "test-password")
    stub_request(:get, "https://api.openbd.jp/v1/get?isbn=9784101010014")
      .to_return(body: file_fixture("openbd.json").read)

    visit new_book_path
    fill_in "email_address", with: "reader@example.test"
    fill_in "password", with: "test-password"
    click_on "Sign in"
    fill_in "ISBN", with: "978-4-10-101001-4"
    click_on "照会"
    assert_field "書名", with: /吾輩は猫である/
    fill_in "書名", with: "吾輩は猫である（蔵書）"
    click_on "保存"
    assert_text "吾輩は猫である（蔵書）"
    assert_link "openBD"
  end
end
