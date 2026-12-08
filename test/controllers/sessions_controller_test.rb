require "test_helper"

class SessionsControllerTest < ActionDispatch::IntegrationTest
  setup { @user = User.take }

  test "new" do
    get new_session_path
    assert_response :success
  end

  test "create with valid credentials" do
    post session_path, params: { email_address: @user.email_address, password: "password" }

    assert_redirected_to root_path
    assert cookies[:session_id]
  end

  test "create with invalid credentials" do
    post session_path, params: { email_address: @user.email_address, password: "wrong" }

    assert_redirected_to new_session_path
    assert_nil cookies[:session_id]
  end

  test "expired sessions are removed and cannot authenticate" do
    sign_in_as(@user)
    record = @user.sessions.sole
    record.update!(created_at: 31.days.ago)

    get books_path
    assert_redirected_to new_session_path
    assert_not Session.exists?(record.id)
  end

  test "the login page has a restrictive CSP with an importmap nonce" do
    get new_session_path
    policy = response.headers.fetch("Content-Security-Policy")
    assert_includes policy, "default-src 'self'"
    assert_includes policy, "'wasm-unsafe-eval'"
    assert_includes policy, "frame-ancestors 'none'"
    nonce = policy[/'nonce-([^']+)'/, 1]
    assert nonce
    assert_select 'script[type="importmap"]', count: 1 do |scripts|
      assert_equal nonce, scripts.first["nonce"]
    end
    assert_includes response.headers.fetch("Permissions-Policy"), "camera=(self)"
  end

  test "destroy" do
    sign_in_as(User.take)

    delete session_path

    assert_redirected_to new_session_path
    assert_empty cookies[:session_id]
  end
end
