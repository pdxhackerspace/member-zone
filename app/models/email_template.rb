class EmailTemplate < ApplicationRecord
  # Template variable definitions with descriptions
  AVAILABLE_VARIABLES = {
    '{{member_name}}' => 'Full name of the member',
    '{{member_email}}' => 'Email address of the member',
    '{{member_username}}' => 'Username of the member',
    '{{organization_name}}' => 'Name of the organization',
    '{{date}}' => 'Current date',
    '{{days_overdue}}' => 'Number of days payment is overdue (payment emails only)',
    '{{cancel_membership_url}}' => 'No-login link that marks membership cancelled, without cancelling payments',
    '{{reason}}' => 'Reason for action (cancellation, ban, or application rejection emails)',
    '{{app_url}}' => 'Base URL of the application',
    '{{training_topic}}' => 'Name of the training topic (training emails only)',
    '{{update_count}}' => 'Phrase for how many updates are in the email, e.g. "are 3 updates" ' \
                          '(training resource updates only)',
    '{{updated_topics}}' => 'Topics included in the update, as a sentence (training resource updates only)',
    '{{resource_updates_html}}' => 'HTML list of what changed, grouped by topic (training resource updates only)',
    '{{resource_updates_text}}' => 'Plain-text list of what changed, grouped by topic (training resource updates only)',
    '{{enforcement_status}}' => 'Whether training is "now enforced" or "no longer enforced" ' \
                                '(training enforcement emails only)',
    '{{enforcement_details}}' => 'Sentence explaining what the enforcement change means for the member ' \
                                 '(training enforcement emails only)',
    '{{training_topic_url}}' => 'Link to the training topic page (training enforcement emails only)',
    '{{invitation_url}}' => 'URL for the invitation to create an account (invitation emails only)',
    '{{invitation_expiry}}' => 'When the invitation expires (invitation emails only)',
    '{{invitation_type}}' => 'Type of membership being offered, e.g. Sponsored Member (invitation emails only)',
    '{{invitation_type_details}}' => 'Description of what the membership type includes (invitation emails only)',
    '{{application_url}}' => 'Direct link to the membership application ' \
                             '(admin new application & staff alert templates)',
    '{{application_age_days}}' => 'How many days a membership application has been pending',
    '{{submitted_at}}' => 'Date the membership application was submitted',
    '{{urgent_item_count}}' => 'Number of urgent admin dashboard items',
    '{{urgent_items_html}}' => 'HTML list of urgent admin dashboard items',
    '{{urgent_items_text}}' => 'Plain-text list of urgent admin dashboard items',
    '{{dashboard_url}}' => 'Direct link to the admin dashboard',
    '{{requester_name}}' => 'Name of the member who requested training',
    '{{requester_email}}' => 'Email address of the member requesting training (if shared)',
    '{{requester_slack}}' => 'Slack handle of the member requesting training (if shared)',
    '{{recipient_role}}' => 'Whether this notification is for a member or trainer',
    '{{trainer_names}}' => 'Comma-separated trainer names notified for a request',
    '{{contact_details}}' => 'Rendered contact details block for training request notifications',
    '{{contact_details_text}}' => 'Plain-text contact lines for training request reminders',
    '{{request_age_days}}' => 'How many days a training request has been waiting (training request reminders only)',
    '{{training_request_url}}' => 'Link to open the training request (training request reminders only)',
    '{{days_since_approval}}' => 'Days since the member was approved (Slack signup and orientation reminders)',
    '{{slack_link_url}}' => 'URL to associate a Slack account (Slack signup nag only; blank when unavailable)',
    '{{slack_link_html}}' => 'Slack self-link paragraph for HTML bodies (blank when unavailable)',
    '{{slack_link_text}}' => 'Slack self-link line for plain-text bodies (blank when unavailable)',
    '{{support_email}}' => 'Address members should write to for help',
    '{{reactivation_months}}' => 'Months a lapsed member can resubscribe without reapplying',
    '{{lapsed_at}}' => 'Date the membership lapsed (lapsed access reminder only)',
    '{{profile_url}}' => 'Link to the member profile (lapsed access reminder only)',
    '{{reactivation_guidance_html}}' => 'Reactivation instructions for HTML bodies (lapsed access reminder only)',
    '{{reactivation_guidance_text}}' => 'Reactivation instructions for plain-text bodies (lapsed access reminder only)',
    '{{access_summary}}' => 'When the lapsed member badged in, e.g. "yesterday" or "3 times between ' \
                            'April 24 and April 27" (lapsed access reminder only)',
    '{{parking_notice_url}}' => 'Link the member can open the permit or ticket at (parking emails only)',
    '{{parking_clear_html}}' => 'Clear button and deadline warning for HTML bodies ' \
                                '(parking issued and reminder emails)',
    '{{parking_clear_text}}' => 'Clear link and deadline warning for plain-text bodies ' \
                                '(parking issued and reminder emails)',
    '{{parking_clear_url}}' => 'Address of the clear page on its own (parking issued and reminder emails)',
    '{{parking_clear_deadline}}' => 'When the clear button stops working, with the time zone ' \
                                    '(parking issued and reminder emails)',
    '{{permit_form_url}}' => 'No-login link to fill in a parking permit (device-issued permit emails only)',
    '{{permit_form_expires_at}}' => 'When the permit form link stops working (device-issued permit emails only)',
    '{{permit_expires_at}}' => 'When the parking permit expires (device-issued permit emails only)',
    '{{device_name}}' => 'Access control device that issued the permit (device-issued permit emails only)',
    '{{membership_state_label}}' => 'Standing that caused delivery to be blocked, e.g. banned (admin only)',
    '{{recipient_name}}' => 'Name of the member the blocked message was addressed to (admin only)',
    '{{delivery_to}}' => 'Address the blocked message was addressed to (admin only)',
    '{{blocked_subject}}' => 'Subject line of the blocked message (admin only)',
    '{{mailer_action}}' => 'Mailer action of the blocked message (admin only)',
    '{{queued_mail_url}}' => 'Link to the rejected queued message (admin only)',
    '{{audit_source_name}}' => 'Name of the audit log source that matched (audit log alerts only)',
    '{{audit_match_count}}' => 'Number of new entries that matched an alert rule (audit log alerts only)',
    '{{audit_matches_html}}' => 'HTML list of the matching entries (audit log alerts only)',
    '{{audit_matches_text}}' => 'Plain-text list of the matching entries (audit log alerts only)',
    '{{audit_log_url}}' => 'Link to this source in the audit log (audit log alerts only)',
    '{{credential_name}}' => 'Provider and label of the credential (credential emails only)',
    '{{credential_expires_at}}' => 'Date the credential expires (credential expiry emails only)',
    '{{credential_names_html}}' => 'HTML list of the credentials that were revoked (credentials revoked only)',
    '{{credential_names_text}}' => 'Plain-text list of the credentials that were revoked (credentials revoked only)',
    '{{credential_reason}}' => 'Why the credentials were revoked, e.g. "your membership is no longer active" ' \
                               '(credentials revoked only)',
    '{{credentials_url}}' => 'Link to the member\'s credentials page (credential emails only)',
    '{{api_token_name}}' => 'Name of the API token (API token emails only)',
    '{{api_token_hint}}' => 'Last four characters of the API token (API token emails only)',
    '{{api_token_holder}}' => 'Member or service account holding the API token (API token emails only)',
    '{{api_token_expires_at}}' => 'Date the API token expires (API token emails only)',
    '{{api_tokens_url}}' => 'Link to the page where the recipient can extend the token (API token emails only)',
    '{{notices_html}}' => 'HTML list of open permits and tickets, each with a clear link ' \
                          '(parking arrival reminder only)',
    '{{notices_text}}' => 'Plain-text list of open permits and tickets, each with a clear link ' \
                          '(parking arrival reminder only)',
    '{{notice_count}}' => 'How many open notices the arrival reminder lists (parking arrival reminder only)',
    '{{pause_reason}}' => 'Why the training was paused, as plain text (training paused only)',
    '{{pause_reason_html}}' => 'Why the training was paused, escaped for HTML bodies (training paused only)',
    '{{add_on_name}}' => 'Name of the add-on (add-on emails only)',
    '{{add_on_identifier}}' => 'Locker number, unit label, or other identifier (add-on emails only)',
    '{{add_on_member_name}}' => 'Member who requested or holds the add-on (add-on emails only)',
    '{{add_on_cost}}' => 'Price of the chosen payment option, or Free or TBD (add-on emails only)',
    '{{add_on_changes}}' => 'What changed, one line per field (add-on changed emails only)',
    '{{add_on_changes_html}}' => 'HTML list of what changed (add-on changed emails only)',
    '{{add_ons_url}}' => 'Link to review the add-on (add-on emails only)',
    '{{add_on_payment_link}}' => 'Link to pay for the add-on, when the plan has one (add-on payment emails only)'
  }.freeze

  PARKING_NOTICE_EDITOR_KEYS = %w[
    parking_permit_issued parking_ticket_issued
    parking_permit_expiring_soon parking_ticket_expiring_soon
    parking_permit_expired parking_ticket_expired
    parking_permit_overdue_reminder parking_ticket_overdue_reminder
    parking_permit_final_reminder parking_ticket_final_reminder
  ].freeze

  PARKING_NOTICE_EDITOR_VARIABLES = %w[
    {{member_name}} {{organization_name}} {{date}}
    {{location}} {{location_detail}} {{description}} {{expires_at}} {{notice_type}}
    {{parking_notice_url}}
    {{parking_clear_html}} {{parking_clear_text}} {{parking_clear_url}} {{parking_clear_deadline}}
  ].freeze

  TEMPLATE_EDITOR_VARIABLES = {
    'api_token_expiring_soon' => %w[
      {{member_name}} {{organization_name}} {{date}} {{api_token_name}} {{api_token_hint}} {{api_token_holder}}
      {{api_token_expires_at}} {{api_tokens_url}}
    ],
    'credential_expiring_soon' => %w[
      {{member_name}} {{organization_name}} {{date}} {{credential_name}} {{credential_expires_at}} {{credentials_url}}
    ],
    'credential_expired' => %w[
      {{member_name}} {{organization_name}} {{date}} {{credential_name}} {{credential_expires_at}} {{credentials_url}}
    ],
    'credentials_revoked' => %w[
      {{member_name}} {{organization_name}} {{date}} {{credential_names_html}} {{credential_names_text}}
      {{credential_reason}} {{credentials_url}}
    ],
    'audit_log_alert' => %w[
      {{member_name}}
      {{organization_name}}
      {{date}}
      {{audit_source_name}}
      {{audit_match_count}}
      {{audit_matches_html}}
      {{audit_matches_text}}
      {{audit_log_url}}
    ],
    'training_requested' => %w[
      {{member_name}}
      {{organization_name}}
      {{training_topic}}
      {{requester_name}}
      {{requester_email}}
      {{requester_slack}}
      {{recipient_role}}
      {{trainer_names}}
      {{contact_details}}
    ],
    'training_request_reminder' => %w[
      {{member_name}}
      {{organization_name}}
      {{training_topic}}
      {{requester_name}}
      {{requester_email}}
      {{requester_slack}}
      {{trainer_names}}
      {{contact_details}}
      {{contact_details_text}}
      {{request_age_days}}
      {{training_request_url}}
    ],
    'parking_arrival_reminder' => %w[
      {{member_name}} {{organization_name}} {{date}} {{notice_count}} {{notices_html}} {{notices_text}}
    ],
    'training_topic_enforcement_changed' => %w[
      {{member_name}} {{organization_name}} {{date}} {{training_topic}} {{enforcement_status}}
      {{enforcement_details}} {{training_topic_url}}
    ],
    'training_paused' => %w[
      {{member_name}} {{organization_name}} {{date}} {{training_topic}} {{pause_reason}} {{pause_reason_html}}
    ],
    'training_resumed' => %w[
      {{member_name}} {{organization_name}} {{date}} {{training_topic}}
    ],
    'training_resources_updated' => %w[
      {{member_name}} {{organization_name}} {{date}} {{update_count}} {{updated_topics}}
      {{resource_updates_html}} {{resource_updates_text}} {{profile_url}}
    ],
    'add_on_requested' => %w[
      {{member_name}} {{organization_name}} {{date}} {{add_on_name}} {{add_on_identifier}}
      {{add_on_member_name}} {{add_on_cost}} {{add_ons_url}}
    ],
    'add_on_approved' => %w[
      {{member_name}} {{organization_name}} {{date}} {{add_on_name}} {{add_on_identifier}}
      {{add_on_member_name}} {{add_on_cost}} {{add_ons_url}}
    ],
    'add_on_declined' => %w[
      {{member_name}} {{organization_name}} {{date}} {{add_on_name}} {{add_on_identifier}}
      {{add_on_member_name}} {{add_on_cost}} {{add_ons_url}}
    ],
    'add_on_added' => %w[
      {{member_name}} {{organization_name}} {{date}} {{add_on_name}} {{add_on_identifier}}
      {{add_on_member_name}} {{add_on_cost}} {{add_ons_url}}
    ],
    'add_on_changed' => %w[
      {{member_name}} {{organization_name}} {{date}} {{add_on_name}} {{add_on_identifier}}
      {{add_on_member_name}} {{add_on_cost}} {{add_on_changes}} {{add_on_changes_html}} {{add_ons_url}}
    ],
    'add_on_removed' => %w[
      {{member_name}} {{organization_name}} {{date}} {{add_on_name}} {{add_on_identifier}}
      {{add_on_member_name}} {{add_on_cost}} {{add_ons_url}}
    ],
    'add_on_payment_needed' => %w[
      {{member_name}} {{organization_name}} {{date}} {{add_on_name}} {{add_on_identifier}}
      {{add_on_member_name}} {{add_on_cost}} {{add_on_payment_link}} {{add_ons_url}}
    ],
    'add_on_payment_lapsed' => %w[
      {{member_name}} {{organization_name}} {{date}} {{add_on_name}} {{add_on_identifier}}
      {{add_on_member_name}} {{add_on_cost}} {{add_on_payment_link}} {{add_ons_url}}
    ]
  }.merge(PARKING_NOTICE_EDITOR_KEYS.index_with { PARKING_NOTICE_EDITOR_VARIABLES }).freeze

  # Default templates that can be seeded
  DEFAULT_TEMPLATES = {
    'application_received' => {
      name: 'Application Received',
      description: 'Sent when a new member application is submitted',
      subject: '{{organization_name}}: Application Received',
      body_html: <<~HTML,
        <h1>Application Received</h1>
        <p>Hello {{member_name}},</p>
        <p>Thank you for applying to join {{organization_name}}!</p>
        <p>We have received your application and it is now being reviewed by our team. You will receive another email once your application has been processed.</p>
        <p>If you have any questions in the meantime, please don't hesitate to reach out.</p>
        <p>Best regards,<br>The {{organization_name}} Team</p>
      HTML
      body_text: <<~TEXT
        Application Received

        Hello {{member_name}},

        Thank you for applying to join {{organization_name}}!

        We have received your application and it is now being reviewed by our team. You will receive another email once your application has been processed.

        If you have any questions in the meantime, please don't hesitate to reach out.

        Best regards,
        The {{organization_name}} Team
      TEXT
    },
    'application_approved' => {
      name: 'Application Approved',
      description: 'Sent when a member application is approved',
      subject: '{{organization_name}}: Welcome! Your Application Has Been Approved',
      body_html: <<~HTML,
        <h1>Welcome to {{organization_name}}!</h1>
        <p>Hello {{member_name}},</p>
        <p><strong>Congratulations!</strong> Your application has been approved and you are now a member of {{organization_name}}.</p>
        <p>Here's what happens next:</p>
        <ul>
          <li>You can now access member-only resources and spaces</li>
          <li>Please make sure your payment method is set up to keep your membership active</li>
          <li>Review our community guidelines and safety policies</li>
        </ul>
        <p>We're excited to have you as part of our community!</p>
        <p>Best regards,<br>The {{organization_name}} Team</p>
      HTML
      body_text: <<~TEXT
        Welcome to {{organization_name}}!

        Hello {{member_name}},

        Congratulations! Your application has been approved and you are now a member of {{organization_name}}.

        Here's what happens next:

        - You can now access member-only resources and spaces
        - Please make sure your payment method is set up to keep your membership active
        - Review our community guidelines and safety policies

        We're excited to have you as part of our community!

        Best regards,
        The {{organization_name}} Team
      TEXT
    },
    'application_rejected' => {
      name: 'Application Rejected',
      description: 'Sent when a membership application is rejected',
      subject: '{{organization_name}}: Update on Your Membership Application',
      body_html: <<~HTML,
        <h1>Application Not Approved</h1>
        <p>Hello {{member_name}},</p>
        <p>Thank you for your interest in joining {{organization_name}}. After careful review, we are not able to approve your membership application at this time.</p>
        {{reason}}
        <p>If you have questions or believe this decision was made in error, please contact us.</p>
        <p>Best regards,<br>The {{organization_name}} Team</p>
      HTML
      body_text: <<~TEXT
        Application Not Approved

        Hello {{member_name}},

        Thank you for your interest in joining {{organization_name}}. After careful review, we are not able to approve your membership application at this time.

        {{reason}}

        If you have questions or believe this decision was made in error, please contact us.

        Best regards,
        The {{organization_name}} Team
      TEXT
    },
    'payment_past_due' => {
      name: 'Payment Past Due',
      description: 'Sent when a member payment is overdue',
      subject: '{{organization_name}}: Payment Reminder',
      body_html: <<~HTML,
        <h1>Payment Reminder</h1>
        <p>Hello {{member_name}},</p>
        <p>This is a friendly reminder that your {{organization_name}} membership payment is past due{{days_overdue}}.</p>
        <p>To keep your membership active and maintain access to our facilities and resources, please update your payment information or make a payment as soon as possible.</p>
        <p>If you're experiencing difficulties or need to discuss payment arrangements, please contact us — we're here to help.</p>
        #{Membership::CancellationNoticeCopy.email_html}
        <p>Thank you for being part of our community!</p>
        <p>Best regards,<br>The {{organization_name}} Team</p>
      HTML
      body_text: <<~TEXT
        Payment Reminder

        Hello {{member_name}},

        This is a friendly reminder that your {{organization_name}} membership payment is past due{{days_overdue}}.

        To keep your membership active and maintain access to our facilities and resources, please update your payment information or make a payment as soon as possible.

        If you're experiencing difficulties or need to discuss payment arrangements, please contact us — we're here to help.

        #{Membership::CancellationNoticeCopy.email_text}
        Thank you for being part of our community!

        Best regards,
        The {{organization_name}} Team
      TEXT
    },
    'membership_cancelled' => {
      name: 'Membership Cancelled',
      description: 'Sent when we learn a membership has been cancelled. The member keeps access until their ' \
                   'paid-through date.',
      subject: '{{organization_name}}: Sorry to see you go',
      body_html: <<~HTML,
        <h1>Sorry to see you go</h1>
        <p>Hello {{member_name}},</p>
        <p>This email confirms that your {{organization_name}} membership has been cancelled.</p>
        {{reason}}
        <p>Your access continues until the end of the period you have already paid for.</p>
        <p>You can reactivate any time within the next {{reactivation_months}} months just by subscribing again —
        there is no need to reapply. After that, or if you run into any difficulty,
        email <a href="mailto:{{support_email}}">{{support_email}}</a> and we will help.</p>
        <p>Thank you for being part of our community.</p>
        <p>Best regards,<br>The {{organization_name}} Team</p>
      HTML
      body_text: <<~TEXT
        Sorry to see you go

        Hello {{member_name}},

        This email confirms that your {{organization_name}} membership has been cancelled.

        {{reason}}

        Your access continues until the end of the period you have already paid for.

        You can reactivate any time within the next {{reactivation_months}} months just by subscribing again — there is no need to reapply. After that, or if you run into any difficulty, email {{support_email}} and we will help.

        Thank you for being part of our community.

        Best regards,
        The {{organization_name}} Team
      TEXT
    },
    'membership_banned' => {
      name: 'Membership Banned',
      description: 'Sent when a member is banned',
      subject: '{{organization_name}}: Account Suspended',
      body_html: <<~HTML,
        <h1>Account Suspended</h1>
        <p>Hello {{member_name}},</p>
        <p>We regret to inform you that your membership with {{organization_name}} has been suspended.</p>
        {{reason}}
        <p>Your access to all member facilities and resources has been immediately revoked.</p>
        <p>If you wish to appeal this decision or have questions, please contact our administration team.</p>
        <p>Regards,<br>The {{organization_name}} Team</p>
      HTML
      body_text: <<~TEXT
        Account Suspended

        Hello {{member_name}},

        We regret to inform you that your membership with {{organization_name}} has been suspended.

        {{reason}}

        Your access to all member facilities and resources has been immediately revoked.

        If you wish to appeal this decision or have questions, please contact our administration team.

        Regards,
        The {{organization_name}} Team
      TEXT
    },
    'membership_lapsed' => {
      name: 'Membership Lapsed',
      description: 'Sent when a member\'s dues have lapsed',
      subject: '{{organization_name}}: Your Membership Dues Have Lapsed',
      body_html: <<~HTML,
        <h1>Membership Dues Lapsed</h1>
        <p>Hello {{member_name}},</p>
        <p>We're writing to let you know that your {{organization_name}} membership dues have lapsed. Your access to member facilities and resources may be affected.</p>
        <p>To restore your membership, please update your payment information or make a payment at your earliest convenience.</p>
        <p>If you're experiencing difficulties or have questions about your membership, please don't hesitate to reach out — we're happy to help.</p>
        <p>Thank you for being part of our community.</p>
        <p>Best regards,<br>The {{organization_name}} Team</p>
      HTML
      body_text: <<~TEXT
        Membership Dues Lapsed

        Hello {{member_name}},

        We're writing to let you know that your {{organization_name}} membership dues have lapsed. Your access to member facilities and resources may be affected.

        To restore your membership, please update your payment information or make a payment at your earliest convenience.

        If you're experiencing difficulties or have questions about your membership, please don't hesitate to reach out — we're happy to help.

        Thank you for being part of our community.

        Best regards,
        The {{organization_name}} Team
      TEXT
    },
    'membership_sponsored' => {
      name: 'Membership Sponsored',
      description: 'Sent when a member receives a sponsored membership',
      subject: '{{organization_name}}: Your Membership Has Been Sponsored!',
      body_html: <<~HTML,
        <h1>Your Membership Has Been Sponsored!</h1>
        <p>Hello {{member_name}},</p>
        <p>Great news! Your membership with {{organization_name}} has been sponsored. This means your membership dues are covered and you can continue to enjoy all member benefits.</p>
        <p>Your access to all member facilities and resources remains fully active.</p>
        <p>If you have any questions about your sponsored membership, please don't hesitate to contact us.</p>
        <p>Best regards,<br>The {{organization_name}} Team</p>
      HTML
      body_text: <<~TEXT
        Your Membership Has Been Sponsored!

        Hello {{member_name}},

        Great news! Your membership with {{organization_name}} has been sponsored. This means your membership dues are covered and you can continue to enjoy all member benefits.

        Your access to all member facilities and resources remains fully active.

        If you have any questions about your sponsored membership, please don't hesitate to contact us.

        Best regards,
        The {{organization_name}} Team
      TEXT
    },
    'admin_new_application' => {
      name: 'Admin: New Application',
      description: 'Admin notice for new applications; includes {{application_url}} (detail page or list fallback).',
      subject: '{{organization_name}}: New Member Application - {{member_name}}',
      body_html: <<~HTML,
        <h1>New Member Application</h1>
        <p>A new member application has been submitted.</p>
        <h2>Applicant Details</h2>
        <table style="border-collapse: collapse; width: 100%;">
          <tr>
            <td style="padding: 8px; border-bottom: 1px solid #ddd;"><strong>Name:</strong></td>
            <td style="padding: 8px; border-bottom: 1px solid #ddd;">{{member_name}}</td>
          </tr>
          <tr>
            <td style="padding: 8px; border-bottom: 1px solid #ddd;"><strong>Email:</strong></td>
            <td style="padding: 8px; border-bottom: 1px solid #ddd;">{{member_email}}</td>
          </tr>
          <tr>
            <td style="padding: 8px; border-bottom: 1px solid #ddd;"><strong>Username:</strong></td>
            <td style="padding: 8px; border-bottom: 1px solid #ddd;">{{member_username}}</td>
          </tr>
        </table>
        <p style="margin-top: 20px;"><a href="{{application_url}}">Open this application in Member Zone</a></p>
        <p>Please review this application and take appropriate action.</p>
      HTML
      body_text: <<~TEXT
        New Member Application

        A new member application has been submitted.

        Applicant Details
        -----------------
        Name: {{member_name}}
        Email: {{member_email}}
        Username: {{member_username}}

        Open in Member Zone: {{application_url}}

        Please review this application and take appropriate action.
      TEXT
    },
    'staff_new_application' => {
      name: 'Staff: New Application (immediate)',
      description: 'Immediate alert to executive application review staff when an application is submitted',
      subject: '{{organization_name}}: New application needs review — {{member_name}}',
      body_html: <<~HTML,
        <h1>New membership application</h1>
        <p>A new membership application has been submitted and needs to be processed.</p>
        <h2>Applicant</h2>
        <table style="border-collapse: collapse; width: 100%;">
          <tr>
            <td style="padding: 8px; border-bottom: 1px solid #ddd;"><strong>Name:</strong></td>
            <td style="padding: 8px; border-bottom: 1px solid #ddd;">{{member_name}}</td>
          </tr>
          <tr>
            <td style="padding: 8px; border-bottom: 1px solid #ddd;"><strong>Email:</strong></td>
            <td style="padding: 8px; border-bottom: 1px solid #ddd;">{{member_email}}</td>
          </tr>
          <tr>
            <td style="padding: 8px; border-bottom: 1px solid #ddd;"><strong>Username:</strong></td>
            <td style="padding: 8px; border-bottom: 1px solid #ddd;">{{member_username}}</td>
          </tr>
        </table>
        <p style="margin-top: 20px;"><a href="{{application_url}}">Open this application in Member Zone</a></p>
      HTML
      body_text: <<~TEXT
        New membership application

        A new membership application has been submitted and needs to be processed.

        Applicant
        ---------
        Name: {{member_name}}
        Email: {{member_email}}
        Username: {{member_username}}

        Open in Member Zone: {{application_url}}
      TEXT
    },
    'staff_application_reminder' => {
      name: 'Staff: Application Reminder',
      description: 'Reminder to ED / Associate ED trained staff when an application is pending after one week',
      subject: '{{organization_name}}: Application overdue for review - {{member_name}}',
      body_html: <<~HTML,
        <h1>Membership application needs review</h1>
        <p>This membership application has been pending for {{application_age_days}} days.</p>
        <h2>Applicant</h2>
        <table style="border-collapse: collapse; width: 100%;">
          <tr>
            <td style="padding: 8px; border-bottom: 1px solid #ddd;"><strong>Name:</strong></td>
            <td style="padding: 8px; border-bottom: 1px solid #ddd;">{{member_name}}</td>
          </tr>
          <tr>
            <td style="padding: 8px; border-bottom: 1px solid #ddd;"><strong>Email:</strong></td>
            <td style="padding: 8px; border-bottom: 1px solid #ddd;">{{member_email}}</td>
          </tr>
          <tr>
            <td style="padding: 8px; border-bottom: 1px solid #ddd;"><strong>Submitted:</strong></td>
            <td style="padding: 8px; border-bottom: 1px solid #ddd;">{{submitted_at}}</td>
          </tr>
        </table>
        <p style="margin-top: 20px;"><a href="{{application_url}}">Open this application in Member Zone</a></p>
        <p>Please accept, reject, or move this application along.</p>
      HTML
      body_text: <<~TEXT
        Membership application needs review

        This membership application has been pending for {{application_age_days}} days.

        Applicant
        ---------
        Name: {{member_name}}
        Email: {{member_email}}
        Submitted: {{submitted_at}}

        Open in Member Zone: {{application_url}}

        Please accept, reject, or move this application along.
      TEXT
    },
    'admin_dashboard_urgent_digest' => {
      name: 'Admin Dashboard: Urgent Items',
      description: 'Daily 9:15am digest of urgent admin dashboard items for executive directors',
      subject: '{{organization_name}}: {{urgent_item_count}} urgent admin dashboard items',
      body_html: <<~HTML,
        <h1>Urgent admin dashboard items</h1>
        <p>The admin dashboard has {{urgent_item_count}} urgent item(s) that need attention.</p>
        {{urgent_items_html}}
        <p><a href="{{dashboard_url}}">Open the admin dashboard</a></p>
      HTML
      body_text: <<~TEXT
        Urgent admin dashboard items

        The admin dashboard has {{urgent_item_count}} urgent item(s) that need attention.

        {{urgent_items_text}}

        Open the admin dashboard: {{dashboard_url}}
      TEXT
    },
    'audit_log_alert' => {
      name: 'Audit Log Alert',
      description: 'Sent to the people following an audit log when new entries match one of its alert rules',
      subject: '{{organization_name}}: {{audit_match_count}} audit log alert(s) from {{audit_source_name}}',
      body_html: <<~HTML,
        <h1>Audit log alert: {{audit_source_name}}</h1>
        <p>Hello {{member_name}},</p>
        <p>{{audit_match_count}} new log entries in <strong>{{audit_source_name}}</strong> matched an alert rule.</p>
        {{audit_matches_html}}
        <p><a href="{{audit_log_url}}">Open this log in Member Zone</a></p>
      HTML
      body_text: <<~TEXT
        Audit log alert: {{audit_source_name}}

        Hello {{member_name}},

        {{audit_match_count}} new log entries in {{audit_source_name}} matched an alert rule.

        {{audit_matches_text}}

        Open this log in Member Zone: {{audit_log_url}}
      TEXT
    },
    'api_token_expiring_soon' => {
      name: 'API Token Expiring Soon',
      description: 'Sent before an API token expires, to its contact or to the token managers',
      subject: '{{organization_name}}: API token "{{api_token_name}}" expires soon',
      body_html: <<~HTML,
        <h1>Your API token expires soon</h1>
        <p>Hello {{member_name}},</p>
        <p>The API token <strong>{{api_token_name}}</strong> (ending <code>{{api_token_hint}}</code>, held by {{api_token_holder}}) expires on {{api_token_expires_at}}.</p>
        <p>If it is still in use, extend it before then — it keeps the same secret, so nothing using it needs to change. If nothing uses it any more, you can let it lapse.</p>
        <p><a href="{{api_tokens_url}}">Open API tokens</a></p>
      HTML
      body_text: <<~TEXT
        Your API token expires soon

        Hello {{member_name}},

        The API token "{{api_token_name}}" (ending {{api_token_hint}}, held by {{api_token_holder}}) expires on {{api_token_expires_at}}.

        If it is still in use, extend it before then. It keeps the same secret, so nothing using it needs to change. If nothing uses it any more, you can let it lapse.

        Open API tokens: {{api_tokens_url}}
      TEXT
    },
    'credential_expiring_soon' => {
      name: 'Credential Expiring Soon',
      description: 'Sent a week before an issued credential (API key, app password) expires',
      subject: '{{organization_name}}: Your credential expires soon',
      body_html: <<~HTML,
        <h1>Your credential expires soon</h1>
        <p>Hello {{member_name}},</p>
        <p>Your credential <strong>{{credential_name}}</strong> expires on {{credential_expires_at}}.</p>
        <p>To keep working without interruption, request a replacement before then.</p>
        <p><a href="{{credentials_url}}">Open your credentials</a></p>
      HTML
      body_text: <<~TEXT
        Your credential expires soon

        Hello {{member_name}},

        Your credential {{credential_name}} expires on {{credential_expires_at}}.

        To keep working without interruption, request a replacement before then.

        Open your credentials: {{credentials_url}}
      TEXT
    },
    'credential_expired' => {
      name: 'Credential Expired',
      description: 'Sent when an issued credential (API key, app password) has expired',
      subject: '{{organization_name}}: Your credential has expired',
      body_html: <<~HTML,
        <h1>Your credential has expired</h1>
        <p>Hello {{member_name}},</p>
        <p>Your credential <strong>{{credential_name}}</strong> expired on {{credential_expires_at}} and no longer works.</p>
        <p>If you still need it, you can request a new one.</p>
        <p><a href="{{credentials_url}}">Open your credentials</a></p>
      HTML
      body_text: <<~TEXT
        Your credential has expired

        Hello {{member_name}},

        Your credential {{credential_name}} expired on {{credential_expires_at}} and no longer works.

        If you still need it, you can request a new one.

        Open your credentials: {{credentials_url}}
      TEXT
    },
    'credentials_revoked' => {
      name: 'Credentials Revoked',
      description: 'Sent when a member\'s credentials are revoked automatically, e.g. because their membership lapsed',
      subject: '{{organization_name}}: Your credentials were revoked',
      body_html: <<~HTML,
        <h1>Your credentials were revoked</h1>
        <p>Hello {{member_name}},</p>
        <p>We revoked the following credentials because {{credential_reason}}:</p>
        {{credential_names_html}}
        <p>They no longer work. Revoked credentials cannot be restored; once you are able to, you can request new ones.</p>
        <p><a href="{{credentials_url}}">Open your credentials</a></p>
      HTML
      body_text: <<~TEXT
        Your credentials were revoked

        Hello {{member_name}},

        We revoked the following credentials because {{credential_reason}}:

        {{credential_names_text}}

        They no longer work. Revoked credentials cannot be restored; once you are able to, you can request new ones.

        Open your credentials: {{credentials_url}}
      TEXT
    },
    'training_requested' => {
      name: 'Training Requested',
      description: 'Sent when a member requests training in a topic',
      subject: '{{organization_name}}: Training request for {{training_topic}}',
      body_html: <<~HTML,
        <h1>Training Request: {{training_topic}}</h1>
        <p>Hello {{member_name}},</p>
        <p>A training request has been submitted for <strong>{{training_topic}}</strong>.</p>
        <p><strong>Recipient role:</strong> {{recipient_role}}</p>
        <h2>Requester details</h2>
        <ul>
          <li><strong>Name:</strong> {{requester_name}}</li>
          <li><strong>Email:</strong> {{requester_email}}</li>
          <li><strong>Slack:</strong> {{requester_slack}}</li>
        </ul>
        <p>{{contact_details}}</p>
        <p>Trainers notified: {{trainer_names}}</p>
        <p>You can respond in Member Zone from your profile dashboard.</p>
      HTML
      body_text: <<~TEXT
        Training Request: {{training_topic}}

        Hello {{member_name}},

        A training request has been submitted for {{training_topic}}.
        Recipient role: {{recipient_role}}

        Requester details:
        - Name: {{requester_name}}
        - Email: {{requester_email}}
        - Slack: {{requester_slack}}

        {{contact_details}}

        Trainers notified: {{trainer_names}}

        You can respond in Member Zone from your profile dashboard.
      TEXT
    },
    'training_request_reminder' => {
      name: 'Training Request Reminder',
      description: 'Sent to trainers while a training request is still waiting',
      subject: '{{organization_name}}: Training request still waiting - {{training_topic}}',
      body_html: <<~HTML,
        <h1>Training request still waiting</h1>
        <p>Hello {{member_name}},</p>
        <p>A request for <strong>{{training_topic}}</strong> from {{requester_name}} has been waiting {{request_age_days}} days.</p>
        <p>{{contact_details}}</p>
        <p>Trainers: {{trainer_names}}</p>
        <p><a href="{{training_request_url}}">Open this request</a></p>
      HTML
      body_text: <<~TEXT
        Training request still waiting

        Hello {{member_name}},

        A request for {{training_topic}} from {{requester_name}} has been waiting {{request_age_days}} days.

        {{contact_details_text}}

        Trainers: {{trainer_names}}

        Open this request: {{training_request_url}}
      TEXT
    },
    'training_completed' => {
      name: 'Training Completed',
      description: 'Sent when a member completes training on a topic',
      subject: '{{organization_name}}: You\'re Now Trained in {{training_topic}}!',
      body_html: <<~HTML,
        <h1>Training Complete: {{training_topic}}</h1>
        <p>Hello {{member_name}},</p>
        <p>Congratulations! You've been marked as trained in <strong>{{training_topic}}</strong> at {{organization_name}}.</p>
        <p>You now have access to the equipment, resources, and spaces associated with this training. Any related documentation and links are available on your profile page under your training section.</p>
        <p>Please remember to follow all safety guidelines and operating procedures. If you have any questions, don't hesitate to ask a trainer or staff member.</p>
        <p>Happy making!</p>
        <p>Best regards,<br>The {{organization_name}} Team</p>
      HTML
      body_text: <<~TEXT
        Training Complete: {{training_topic}}

        Hello {{member_name}},

        Congratulations! You've been marked as trained in {{training_topic}} at {{organization_name}}.

        You now have access to the equipment, resources, and spaces associated with this training. Any related documentation and links are available on your profile page under your training section.

        Please remember to follow all safety guidelines and operating procedures. If you have any questions, don't hesitate to ask a trainer or staff member.

        Happy making!

        Best regards,
        The {{organization_name}} Team
      TEXT
    },
    'training_topic_enforcement_changed' => {
      name: 'Training Enforcement Changed',
      description: 'Sent, when the editor chooses, after a training topic becomes enforced or stops being enforced',
      subject: '{{organization_name}}: Training for {{training_topic}} is {{enforcement_status}}',
      body_html: <<~HTML,
        <h1>{{training_topic}}: training {{enforcement_status}}</h1>
        <p>Hello {{member_name}},</p>
        <p>Training for <strong>{{training_topic}}</strong> is {{enforcement_status}} at {{organization_name}}.</p>
        <p>{{enforcement_details}}</p>
        <p>You can see the topic, its trainers, and its training materials here: <a href="{{training_topic_url}}">{{training_topic_url}}</a></p>
        <p>Best regards,<br>The {{organization_name}} Team</p>
      HTML
      body_text: <<~TEXT
        {{training_topic}}: training {{enforcement_status}}

        Hello {{member_name}},

        Training for {{training_topic}} is {{enforcement_status}} at {{organization_name}}.

        {{enforcement_details}}

        You can see the topic, its trainers, and its training materials here: {{training_topic_url}}

        Best regards,
        The {{organization_name}} Team
      TEXT
    },
    'training_resources_updated' => {
      name: 'Training Resource Updates',
      description: 'Sent when documents or links change for a topic a member is trained in or trains',
      subject: '{{organization_name}}: Updates for {{updated_topics}}',
      body_html: <<~HTML,
        <h1>Updates for topics you know</h1>
        <p>Hello {{member_name}},</p>
        <p>There {{update_count}} for <strong>{{updated_topics}}</strong> at {{organization_name}}.</p>
        {{resource_updates_html}}
        <p>You can open these from your profile: <a href="{{profile_url}}">{{profile_url}}</a></p>
        <p>Best regards,<br>The {{organization_name}} Team</p>
      HTML
      body_text: <<~TEXT
        Updates for topics you know

        Hello {{member_name}},

        There {{update_count}} for {{updated_topics}} at {{organization_name}}.

        {{resource_updates_text}}

        You can open these from your profile: {{profile_url}}

        Best regards,
        The {{organization_name}} Team
      TEXT
    },
    'member_invitation' => {
      name: 'Member Invitation',
      description: 'Sent to invite someone to create a new member account',
      subject: '{{organization_name}}: You\'re Invited to Join as a {{invitation_type}}!',
      body_html: <<~HTML,
        <h1>You're Invited!</h1>
        <p>Hello,</p>
        <p>You've been invited to join <strong>{{organization_name}}</strong> as a <strong>{{invitation_type}}</strong>.</p>
        <p>{{invitation_type_details}}</p>
        <p>Click the link below to get started:</p>
        <p><a href="{{invitation_url}}" style="display: inline-block; padding: 12px 24px; background-color: #0d6efd; color: #ffffff; text-decoration: none; border-radius: 6px; font-weight: bold;">Create Your Account</a></p>
        <p>Or copy and paste this URL into your browser:</p>
        <p>{{invitation_url}}</p>
        <p><em>This invitation expires {{invitation_expiry}}.</em></p>
        <p>If you have any questions, please reach out to us.</p>
        <p>Best regards,<br>The {{organization_name}} Team</p>
      HTML
      body_text: <<~TEXT
        You're Invited!

        Hello,

        You've been invited to join {{organization_name}} as a {{invitation_type}}.

        {{invitation_type_details}}

        Click here to get started: {{invitation_url}}

        This invitation expires {{invitation_expiry}}.

        If you have any questions, please reach out to us.

        Best regards,
        The {{organization_name}} Team
      TEXT
    },
    'trainer_capability_granted' => {
      name: 'Trainer Capability Granted',
      description: 'Sent when a member is granted the ability to train others',
      subject: '{{organization_name}}: You Can Now Train Others in {{training_topic}}!',
      body_html: <<~HTML,
        <h1>You're a Trainer: {{training_topic}}</h1>
        <p>Hello {{member_name}},</p>
        <p>Great news! You've been granted the ability to train other members in <strong>{{training_topic}}</strong> at {{organization_name}}.</p>
        <p>As a trainer, you can mark members as trained once they've completed their training with you. To do this:</p>
        <ol>
          <li>Go to the <strong>Train a Member</strong> page from the dashboard</li>
          <li>Search for the member you've trained</li>
          <li>Select <strong>{{training_topic}}</strong> and mark them as trained</li>
        </ol>
        <p>Thank you for helping grow our community's skills!</p>
        <p>Best regards,<br>The {{organization_name}} Team</p>
      HTML
      body_text: <<~TEXT
        You're a Trainer: {{training_topic}}

        Hello {{member_name}},

        Great news! You've been granted the ability to train other members in {{training_topic}} at {{organization_name}}.

        As a trainer, you can mark members as trained once they've completed their training with you. To do this:

        1. Go to the Train a Member page from the dashboard
        2. Search for the member you've trained
        3. Select {{training_topic}} and mark them as trained

        Thank you for helping grow our community's skills!

        Best regards,
        The {{organization_name}} Team
      TEXT
    },
    'training_paused' => {
      name: 'Training Paused',
      description: 'Sent when a member\'s training in a topic is paused',
      subject: '{{organization_name}}: Your {{training_topic}} Training Is Paused',
      body_html: <<~HTML,
        <h1>Training Paused: {{training_topic}}</h1>
        <p>Hello {{member_name}},</p>
        <p>Your training in <strong>{{training_topic}}</strong> at {{organization_name}} has been paused.</p>
        <p><strong>Reason:</strong> {{pause_reason_html}}</p>
        <p>While it is paused, access that depends on this training is turned off. Your training record is kept, and it can be resumed once the reason above has been addressed.</p>
        <p>If you have questions, please talk to a trainer for this topic or a staff member.</p>
        <p>Best regards,<br>The {{organization_name}} Team</p>
      HTML
      body_text: <<~TEXT
        Training Paused: {{training_topic}}

        Hello {{member_name}},

        Your training in {{training_topic}} at {{organization_name}} has been paused.

        Reason: {{pause_reason}}

        While it is paused, access that depends on this training is turned off. Your training record is kept, and it can be resumed once the reason above has been addressed.

        If you have questions, please talk to a trainer for this topic or a staff member.

        Best regards,
        The {{organization_name}} Team
      TEXT
    },
    'training_resumed' => {
      name: 'Training Resumed',
      description: 'Sent when a member\'s paused training in a topic is resumed',
      subject: '{{organization_name}}: Your {{training_topic}} Training Has Resumed',
      body_html: <<~HTML,
        <h1>Training Resumed: {{training_topic}}</h1>
        <p>Hello {{member_name}},</p>
        <p>Your training in <strong>{{training_topic}}</strong> at {{organization_name}} is no longer paused.</p>
        <p>Access that depends on this training has been restored. Please keep following all safety guidelines and operating procedures.</p>
        <p>Best regards,<br>The {{organization_name}} Team</p>
      HTML
      body_text: <<~TEXT
        Training Resumed: {{training_topic}}

        Hello {{member_name}},

        Your training in {{training_topic}} at {{organization_name}} is no longer paused.

        Access that depends on this training has been restored. Please keep following all safety guidelines and operating procedures.

        Best regards,
        The {{organization_name}} Team
      TEXT
    },
    'slack_signup_reminder' => {
      name: 'Slack Signup Reminder',
      description: 'Gentle reminder to active members without a linked Slack account',
      subject: '{{organization_name}}: Join us on Slack',
      body_html: <<~HTML,
        <p>Hi {{member_name}},</p>
        <p>We noticed your {{organization_name}} profile is not linked to our Slack workspace yet.</p>
        <p>Slack is where members coordinate shop time, ask questions, and hear about events. When you have a moment, please join us there.</p>
        {{slack_link_html}}
        <p>If you do not have a Slack account yet, reply to this email or ask an admin for an invite.</p>
        <p>Thanks,<br>The {{organization_name}} Team</p>
      HTML
      body_text: <<~TEXT
        Hi {{member_name}},

        We noticed your {{organization_name}} profile is not linked to our Slack workspace yet.

        Slack is where members coordinate shop time, ask questions, and hear about events. When you have a moment, please join us there.

        {{slack_link_text}}If you do not have a Slack account yet, reply to this email or ask an admin for an invite.

        Thanks,
        The {{organization_name}} Team
      TEXT
    },
    'application_link_reminder' => {
      name: 'Application Link Reminder',
      description: 'Reminder when someone requested a membership application link but has not submitted yet',
      subject: '{{organization_name}}: Complete your membership application',
      body_html: <<~HTML,
        <p>Hello,</p>
        <p>You recently requested a link to apply for membership at {{organization_name}}, but we have not received your application yet.</p>
        <p style="margin-top: 20px;"><a href="{{application_url}}">Continue your membership application</a></p>
        <p>This link expires soon. If you no longer wish to apply, you can ignore this email.</p>
        <p>Best regards,<br>The {{organization_name}} Team</p>
      HTML
      body_text: <<~TEXT
        Hello,

        You recently requested a link to apply for membership at {{organization_name}}, but we have not received your application yet.

        Continue your membership application: {{application_url}}

        This link expires soon. If you no longer wish to apply, you can ignore this email.

        Best regards,
        The {{organization_name}} Team
      TEXT
    },
    'orientation_reminder' => {
      name: 'Orientation Reminder',
      description: 'Reminder to approved members who have not had their building access orientation yet',
      subject: '{{organization_name}}: Book your building access orientation',
      body_html: <<~HTML,
        <p>Hi {{member_name}},</p>
        <p>Welcome to {{organization_name}}! Your membership was approved {{days_since_approval}} days ago, but we have not recorded your building access orientation yet.</p>
        <p>Orientation is a short walkthrough covering how to get in, how to stay safe, and how the space works. We cannot issue you a key until you have done it, so it is the one thing standing between you and the shop.</p>
        <p>Reply to this email and we will find you a time.</p>
        <p>See you soon,<br>The {{organization_name}} Team</p>
      HTML
      body_text: <<~TEXT
        Hi {{member_name}},

        Welcome to {{organization_name}}! Your membership was approved {{days_since_approval}} days ago, but we have not recorded your building access orientation yet.

        Orientation is a short walkthrough covering how to get in, how to stay safe, and how the space works. We cannot issue you a key until you have done it, so it is the one thing standing between you and the shop.

        Reply to this email and we will find you a time.

        See you soon,
        The {{organization_name}} Team
      TEXT
    },
    'lapsed_access_reminder' => {
      name: 'Lapsed Member Access Reminder',
      description: 'Sent when an inactive member badged in within the reminder lookback window',
      subject: '{{organization_name}}: Your membership has lapsed',
      body_html: <<~HTML,
        <h1>Membership lapsed</h1>
        <p>Hello {{member_name}},</p>
        <p>Our access logs show you used {{organization_name}} facilities {{access_summary}}, but your membership lapsed on {{lapsed_at}}.</p>
        <p>{{reactivation_guidance_html}}</p>
        <p>Visit your <a href="{{profile_url}}">member profile</a> for reactivation options, or email <a href="mailto:{{support_email}}">{{support_email}}</a> if you need help.</p>
        <p>Best regards,<br>The {{organization_name}} Team</p>
      HTML
      body_text: <<~TEXT
        Membership lapsed

        Hello {{member_name}},

        Our access logs show you used {{organization_name}} facilities {{access_summary}}, but your membership lapsed on {{lapsed_at}}.

        {{reactivation_guidance_text}}

        Visit your member profile for reactivation options: {{profile_url}}
        Or email {{support_email}} if you need help.

        Best regards,
        The {{organization_name}} Team
      TEXT
    },
    'parking_permit_form_link' => {
      name: 'Parking Permit Form Link',
      description: 'Sent when a member asks an access control device for a parking permit to fill in online',
      subject: '{{organization_name}}: Fill in your parking permit',
      body_html: <<~HTML,
        <h1>Your parking permit</h1>
        <p>Hello {{member_name}},</p>
        <p>You asked for a parking permit at {{device_name}}. Use the link below to fill it in and print it.</p>
        <p><a href="{{permit_form_url}}">Fill in your parking permit</a></p>
        <p>This link works until {{permit_form_expires_at}} and does not sign you in to Member Zone.</p>
        <p>Best regards,<br>The {{organization_name}} Team</p>
      HTML
      body_text: <<~TEXT
        Your parking permit

        Hello {{member_name}},

        You asked for a parking permit at {{device_name}}. Use the link below to fill it in and print it.

        {{permit_form_url}}

        This link works until {{permit_form_expires_at}} and does not sign you in to Member Zone.

        Best regards,
        The {{organization_name}} Team
      TEXT
    },
    'parking_permit_blank_issued' => {
      name: 'Blank Parking Permit Issued',
      description: 'Sent when an access control device issues a blank parking permit for the member to hand-write',
      subject: '{{organization_name}}: Your parking permit, valid until {{permit_expires_at}}',
      body_html: <<~HTML,
        <h1>Parking permit issued</h1>
        <p>Hello {{member_name}},</p>
        <p>{{device_name}} issued you a blank parking permit, valid until {{permit_expires_at}}. Write your details on it and display it with your project.</p>
        <p>Please also record what you parked and where, so the space knows whose it is:</p>
        <p><a href="{{permit_form_url}}">Fill in your permit online</a></p>
        <p>This link works until {{permit_form_expires_at}} and does not sign you in. You can also update the permit from your <a href="{{parking_notice_url}}">member profile</a>.</p>
        <p>Best regards,<br>The {{organization_name}} Team</p>
      HTML
      body_text: <<~TEXT
        Parking permit issued

        Hello {{member_name}},

        {{device_name}} issued you a blank parking permit, valid until {{permit_expires_at}}. Write your details on it and display it with your project.

        Please also record what you parked and where, so the space knows whose it is:

        {{permit_form_url}}

        This link works until {{permit_form_expires_at}} and does not sign you in. You can also update the permit from your member profile: {{parking_notice_url}}

        Best regards,
        The {{organization_name}} Team
      TEXT
    },
    'parking_permit_details_reminder' => {
      name: 'Parking Permit Details Reminder',
      description: 'Reminder to fill in a blank parking permit online',
      subject: '{{organization_name}}: Please fill in your parking permit',
      body_html: <<~HTML,
        <h1>Fill in your parking permit</h1>
        <p>Hello {{member_name}},</p>
        <p>You have a parking permit valid until {{permit_expires_at}}, but we don't have its details yet. Please record what you parked and where:</p>
        <p><a href="{{permit_form_url}}">Fill in your permit online</a></p>
        <p>This link works until {{permit_form_expires_at}} and does not sign you in. You can also update the permit from your <a href="{{parking_notice_url}}">member profile</a>.</p>
        <p>Best regards,<br>The {{organization_name}} Team</p>
      HTML
      body_text: <<~TEXT
        Fill in your parking permit

        Hello {{member_name}},

        You have a parking permit valid until {{permit_expires_at}}, but we don't have its details yet. Please record what you parked and where:

        {{permit_form_url}}

        This link works until {{permit_form_expires_at}} and does not sign you in. You can also update the permit from your member profile: {{parking_notice_url}}

        Best regards,
        The {{organization_name}} Team
      TEXT
    },
    'parking_arrival_reminder' => {
      name: 'Parking Arrival Reminder',
      description: 'Sent when a member arrives with an open parking permit or ticket',
      subject: '{{organization_name}}: Open parking to take care of',
      body_html: <<~HTML,
        <h1>Open parking to take care of</h1>
        <p>Hello {{member_name}},</p>
        <p>You just arrived, and you still have open parking. Each link below opens that one notice and lets you clear it. The link does not sign you in.</p>
        {{notices_html}}
        <p>Best regards,<br>The {{organization_name}} Team</p>
      HTML
      body_text: <<~TEXT
        Open parking to take care of

        Hello {{member_name}},

        You just arrived, and you still have open parking. Each link below opens that one notice and lets you clear it. The link does not sign you in.

        {{notices_text}}

        Best regards,
        The {{organization_name}} Team
      TEXT
    },
    'add_on_requested' => {
      name: 'Admin: Add-on Requested',
      description: 'Sent to staff when a member requests an add-on that needs approval',
      subject: '{{organization_name}}: {{add_on_member_name}} requested {{add_on_name}}',
      body_html: <<~HTML,
        <h1>Add-on request</h1>
        <p>Hello {{member_name}},</p>
        <p><strong>{{add_on_member_name}}</strong> requested <strong>{{add_on_name}}</strong> ({{add_on_identifier}}).</p>
        <p>Cost: {{add_on_cost}}</p>
        <p><a href="{{add_ons_url}}">Review add-ons</a></p>
      HTML
      body_text: <<~TEXT
        Add-on request

        Hello {{member_name}},

        {{add_on_member_name}} requested {{add_on_name}} ({{add_on_identifier}}).

        Cost: {{add_on_cost}}

        Review add-ons: {{add_ons_url}}
      TEXT
    },
    'add_on_approved' => {
      name: 'Add-on Approved',
      description: 'Sent when a member add-on request is approved',
      subject: '{{organization_name}}: Your {{add_on_name}} was approved',
      body_html: <<~HTML,
        <h1>Add-on approved</h1>
        <p>Hello {{member_name}},</p>
        <p>Your request for <strong>{{add_on_name}}</strong> ({{add_on_identifier}}) was approved.</p>
        <p>Cost: {{add_on_cost}}</p>
        <p><a href="{{add_ons_url}}">View your add-on</a></p>
      HTML
      body_text: <<~TEXT
        Add-on approved

        Hello {{member_name}},

        Your request for {{add_on_name}} ({{add_on_identifier}}) was approved.

        Cost: {{add_on_cost}}

        View your add-on: {{add_ons_url}}
      TEXT
    },
    'add_on_declined' => {
      name: 'Add-on Declined',
      description: 'Sent when a member add-on request is declined',
      subject: '{{organization_name}}: Your {{add_on_name}} request was declined',
      body_html: <<~HTML,
        <h1>Add-on declined</h1>
        <p>Hello {{member_name}},</p>
        <p>Your request for <strong>{{add_on_name}}</strong> ({{add_on_identifier}}) was declined.</p>
        <p><a href="{{add_ons_url}}">View your add-ons</a></p>
      HTML
      body_text: <<~TEXT
        Add-on declined

        Hello {{member_name}},

        Your request for {{add_on_name}} ({{add_on_identifier}}) was declined.

        View your add-ons: {{add_ons_url}}
      TEXT
    },
    'add_on_added' => {
      name: 'Add-on Added',
      description: 'Sent when an add-on is added to a member account',
      subject: '{{organization_name}}: {{add_on_name}} is on your account',
      body_html: <<~HTML,
        <h1>Add-on added</h1>
        <p>Hello {{member_name}},</p>
        <p><strong>{{add_on_name}}</strong> ({{add_on_identifier}}) is on your account.</p>
        <p>Cost: {{add_on_cost}}</p>
        <p><a href="{{add_ons_url}}">View your add-on</a></p>
      HTML
      body_text: <<~TEXT
        Add-on added

        Hello {{member_name}},

        {{add_on_name}} ({{add_on_identifier}}) is on your account.

        Cost: {{add_on_cost}}

        View your add-on: {{add_ons_url}}
      TEXT
    },
    'add_on_changed' => {
      name: 'Add-on Changed',
      description: 'Sent when an add-on on a member account changes',
      subject: '{{organization_name}}: Your {{add_on_name}} was changed',
      body_html: <<~HTML,
        <h1>Add-on changed</h1>
        <p>Hello {{member_name}},</p>
        <p><strong>{{add_on_name}}</strong> ({{add_on_identifier}}) on your account was changed.</p>
        {{add_on_changes_html}}
        <p>Cost: {{add_on_cost}}</p>
        <p><a href="{{add_ons_url}}">View your add-on</a></p>
      HTML
      body_text: <<~TEXT
        Add-on changed

        Hello {{member_name}},

        {{add_on_name}} ({{add_on_identifier}}) on your account was changed.

        {{add_on_changes}}

        Cost: {{add_on_cost}}

        View your add-on: {{add_ons_url}}
      TEXT
    },
    'add_on_removed' => {
      name: 'Add-on Removed',
      description: 'Sent when an add-on is removed from a member account',
      subject: '{{organization_name}}: {{add_on_name}} was removed from your account',
      body_html: <<~HTML,
        <h1>Add-on removed</h1>
        <p>Hello {{member_name}},</p>
        <p><strong>{{add_on_name}}</strong> ({{add_on_identifier}}) is no longer on your account.</p>
        <p>Cost: {{add_on_cost}}</p>
        <p><a href="{{add_ons_url}}">View your add-ons</a></p>
      HTML
      body_text: <<~TEXT
        Add-on removed

        Hello {{member_name}},

        {{add_on_name}} ({{add_on_identifier}}) is no longer on your account.

        Cost: {{add_on_cost}}

        View your add-ons: {{add_ons_url}}
      TEXT
    },
    'add_on_payment_needed' => {
      name: 'Add-on Payment Needed',
      description: 'Reminder to pay for an add-on once the grace period has passed',
      subject: '{{organization_name}}: Payment needed for {{add_on_name}}',
      body_html: <<~HTML,
        <h1>Payment needed</h1>
        <p>Hello {{member_name}},</p>
        <p><strong>{{add_on_name}}</strong> ({{add_on_identifier}}) is on your account, and we don't have a payment covering it.</p>
        <p>Cost: {{add_on_cost}}</p>
        <p><a href="{{add_on_payment_link}}">Pay for this add-on</a></p>
      HTML
      body_text: <<~TEXT
        Payment needed

        Hello {{member_name}},

        {{add_on_name}} ({{add_on_identifier}}) is on your account, and we don't have a payment covering it.

        Cost: {{add_on_cost}}

        Pay for this add-on: {{add_on_payment_link}}
      TEXT
    },
    'add_on_payment_lapsed' => {
      name: 'Add-on Payment Stopped',
      description: 'Sent once when a Shopify subscription stops covering an add-on',
      subject: '{{organization_name}}: Payment stopped for {{add_on_name}}',
      body_html: <<~HTML,
        <h1>Payment stopped</h1>
        <p>Hello {{member_name}},</p>
        <p>The Shopify subscription that was paying for <strong>{{add_on_name}}</strong> ({{add_on_identifier}}) is no longer covering it. The add-on is still on your account.</p>
        <p>Cost: {{add_on_cost}}</p>
        <p><a href="{{add_on_payment_link}}">Pay for this add-on</a></p>
      HTML
      body_text: <<~TEXT
        Payment stopped

        Hello {{member_name}},

        The Shopify subscription that was paying for {{add_on_name}} ({{add_on_identifier}}) is no longer covering it. The add-on is still on your account.

        Cost: {{add_on_cost}}

        Pay for this add-on: {{add_on_payment_link}}
      TEXT
    },
    'blocked_recipient_delivery_attempt' => {
      name: 'Admin: Blocked Recipient Delivery',
      description: 'Warns admins when outbound mail to a banned or deceased member was blocked',
      subject: '{{organization_name}}: Blocked email to {{membership_state_label}} member',
      body_html: <<~HTML,
        <h1>Blocked email delivery</h1>
        <p>Member Zone refused to send an email because the recipient is marked as <strong>{{membership_state_label}}</strong>.</p>
        <h2>Recipient</h2>
        <p><strong>Name:</strong> {{recipient_name}}<br>
        <strong>Email:</strong> {{delivery_to}}<br>
        <strong>Status:</strong> {{membership_state_label}}</p>
        <h2>Blocked message</h2>
        <p><strong>Subject:</strong> {{blocked_subject}}<br>
        <strong>Action:</strong> {{mailer_action}}</p>
        <p><a href="{{queued_mail_url}}">View the rejected queued message</a></p>
        <p>The message was not sent. Review the member's profile if this delivery was unexpected.</p>
      HTML
      body_text: <<~TEXT
        Blocked email delivery

        Member Zone refused to send an email because the recipient is marked as {{membership_state_label}}.

        Recipient
        ---------
        Name: {{recipient_name}}
        Email: {{delivery_to}}
        Status: {{membership_state_label}}

        Blocked message
        ---------------
        Subject: {{blocked_subject}}
        Action: {{mailer_action}}

        View the rejected queued message: {{queued_mail_url}}

        The message was not sent. Review the member's profile if this delivery was unexpected.
      TEXT
    }
  }.tap do |templates|
    templates['slack_signup_nag'] = templates['slack_signup_reminder']
    templates['staff_application_nag'] = templates['staff_application_reminder']
  end.freeze

  validates :key, presence: true, uniqueness: true
  validates :name, presence: true
  validates :subject, presence: true
  validates :body_html, presence: true
  validates :body_text, presence: true

  before_validation :clear_send_immediately_if_blocked

  scope :enabled, -> { where(enabled: true) }
  scope :disabled, -> { where(enabled: false) }
  scope :needs_review, -> { where(needs_review: true) }
  scope :reviewed, -> { where(needs_review: false) }
  scope :send_immediately, -> { where(send_immediately: true) }
  scope :immediate_send_blocked, -> { where(block_send_immediately: true) }
  scope :ordered, -> { order(:name) }

  # Find a template by key, returns nil if not found or disabled
  def self.find_enabled(key)
    find_by(key: key, enabled: true)
  end

  def self.editor_variables_for(key)
    keys = TEMPLATE_EDITOR_VARIABLES.fetch(key, AVAILABLE_VARIABLES.keys)
    keys.filter_map { |var| [var, AVAILABLE_VARIABLES[var]] if AVAILABLE_VARIABLES.key?(var) }.to_h
  end

  def editor_variables
    self.class.editor_variables_for(key)
  end

  # Render the template with given variables
  def render(variables = {})
    {
      subject: substitute_variables(subject, variables),
      body_html: substitute_variables(body_html, variables),
      body_text: substitute_variables(body_text, variables)
    }
  end

  # Preview the template with sample data
  def preview
    render(PreviewVariables.all)
  end

  # Seed default templates
  def self.seed_defaults!
    DEFAULT_TEMPLATES.each do |key, attrs|
      find_or_create_by!(key: key) do |template|
        template.assign_attributes(attrs)
      end
    end
  end

  private

  def clear_send_immediately_if_blocked
    self.send_immediately = false if block_send_immediately?
  end

  def substitute_variables(text, variables)
    result = text.dup
    variables.each do |key, value|
      result.gsub!("{{#{key}}}", value.to_s)
    end
    # Remove any remaining unreplaced variables
    result.gsub!(/\{\{[^}]+\}\}/, '')
    result
  end
end
