class MembershipSettingsController < AuthenticatedController
  before_action -> { require_privilege!(:'membership_settings.manage') }
  def show
    @membership_setting = MembershipSetting.instance
  end

  def edit
    @membership_setting = MembershipSetting.instance
  end

  def update
    @membership_setting = MembershipSetting.instance

    if @membership_setting.update(membership_setting_params)
      redirect_to membership_settings_path, notice: 'Membership settings updated successfully.'
    else
      render :edit, status: :unprocessable_content
    end
  end

  private

  # Reminder cadence is not here: it lives on each reminder's own settings row and is edited on
  # the Reminders page.
  def membership_setting_params
    params.expect(membership_setting: %i[reactivation_grace_period_months
                                         invitation_expiry_hours login_link_expiry_hours
                                         admin_login_link_expiry_minutes
                                         application_verification_expiry_hours
                                         manual_payment_due_soon_days
                                         application_review_time_cap_days
                                         application_backlog_overdue_days
                                         slack_signup_reminder_max_account_age_months
                                         new_member_grace_period_days
                                         new_member_expiry_days
                                         payment_grace_period_days
                                         overdue_grace_period_days
                                         planless_payment_window_days
                                         payment_currency_buffer_days
                                         add_on_payment_grace_days
                                         building_access_training_topic_id
                                         training_agreement_enforcement_enabled])
  end
end
