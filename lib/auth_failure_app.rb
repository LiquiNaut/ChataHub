# Login page needs no "sign in" alert
class AuthFailureApp < Devise::FailureApp
  def i18n_message(default = nil)
    super unless (warden_options[:message] || warden_message || default || :unauthenticated) == :unauthenticated
  end
end
