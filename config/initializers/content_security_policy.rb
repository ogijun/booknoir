Rails.application.configure do
  config.content_security_policy do |policy|
    policy.default_src :self
    policy.script_src :self, :wasm_unsafe_eval
    policy.style_src :self
    policy.img_src :self, :https, :data
    policy.connect_src :self
    policy.media_src :self, :blob
    policy.object_src :none
    policy.frame_ancestors :none
  end
  config.content_security_policy_nonce_generator = ->(_request) { SecureRandom.base64(16) }
  # Turbo は進捗バーの <style> を差し込むので、style-src にも nonce を渡す。
  config.content_security_policy_nonce_directives = %w[script-src style-src]

  config.action_dispatch.default_headers["Permissions-Policy"] =
    "camera=(self), microphone=(), geolocation=(), payment=(), usb=(), accelerometer=(), gyroscope=(), magnetometer=(), display-capture=(), fullscreen=()"
end
