module AddOnMailer
  def add_on_requested(user, opts = {})
    add_on_notice('add_on_requested', user, opts, "#{opts_name(opts)} requested an add-on")
  end

  def add_on_approved(user, opts = {})
    add_on_notice('add_on_approved', user, opts, 'Your add-on was approved')
  end

  def add_on_declined(user, opts = {})
    add_on_notice('add_on_declined', user, opts, 'Your add-on request was declined')
  end

  def add_on_added(user, opts = {})
    add_on_notice('add_on_added', user, opts, 'An add-on was added to your account')
  end

  def add_on_changed(user, opts = {})
    add_on_notice('add_on_changed', user, opts, 'An add-on on your account was changed')
  end

  def add_on_removed(user, opts = {})
    add_on_notice('add_on_removed', user, opts, 'An add-on was removed from your account')
  end

  def add_on_payment_needed(user, opts = {})
    add_on_notice('add_on_payment_needed', user, opts, 'Payment needed for an add-on')
  end

  def add_on_payment_lapsed(user, opts = {})
    add_on_notice('add_on_payment_lapsed', user, opts, 'Payment stopped for an add-on')
  end

  private

  def add_on_notice(template_key, user, opts, subject)
    extras = AddOnMailVariables.call(opts)
    @user = user
    @organization = organization_name
    extras.each { |key, value| instance_variable_set(:"@#{key}", value) }
    return if send_from_template(template_key, user, extras)

    mail(to: user.email, subject: "#{@organization}: #{subject}")
  end

  def opts_name(opts)
    opts.to_h.symbolize_keys[:add_on_member_name].presence || 'A member'
  end
end
