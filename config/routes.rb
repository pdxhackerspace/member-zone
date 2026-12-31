Rails.application.routes.draw do
  get 'default_settings/index'
  get 'default_settings/edit'
  get 'default_settings/update'
  get "up" => "rails/health#show", as: :rails_health_check

  # Prometheus scrape endpoint, authenticated by METRICS_TOKEN. See docs/metrics.md.
  get '/metrics', to: 'metrics#show', as: :metrics

  root "dashboard#index"

  get  "/invite/:token",         to: "invite#show",     as: :invite
  post "/invite/:token/accept",  to: "invite#accept",   as: :accept_invite
  get  "/invite/:token/accepted", to: "invite#accepted", as: :invite_accepted

  get "/login", to: "sessions#new"
  get "/apply", to: "pages#apply", as: :apply
  get "/help", to: "pages#help", as: :help
  get "/help/faq", to: "pages#help_faq", as: :help_faq
  get "/help/admin_faq", to: "pages#help_admin_faq", as: :help_admin_faq

  # Application verification gate (must complete before starting application)
  get  "/apply/new",                    to: "application_verifications#gate", as: :apply_new
  post "/apply/new",                    to: "application_verifications#send_verification"
  get  "/apply/new/verify/:token",      to: "application_verifications#verify_email", as: :apply_verify_email
  get  "/apply/new/status/:token",      to: "application_verifications#status", as: :apply_application_status
  get  "/apply/new/check_email",        to: "application_verifications#check_email", as: :apply_check_email
  get  "/apply/new/code_of_conduct.pdf", to: "application_verifications#code_of_conduct_pdf", as: :apply_code_of_conduct_pdf

  # New membership application wizard (requires verified email)
  get  "/apply/new/start",             to: "membership_applications#start", as: :apply_start
  post "/apply/new/start",             to: "membership_applications#save_page"
  get  "/apply/new/page/:page_number", to: "membership_applications#page", as: :apply_page
  post "/apply/new/submit",            to: "membership_applications#submit_application", as: :apply_submit
  get  "/apply/new/confirmation",      to: "membership_applications#confirmation", as: :apply_confirmation
  post "/local_login", to: "sessions#create_local"
  post "/rfid_login", to: "sessions#create_rfid"
  get "/rfid_login/wait", to: "sessions#rfid_wait", as: :rfid_wait
  get "/rfid_login/verify", to: "sessions#rfid_verify", as: :rfid_verify
  get "/rfid_login/check_webhook", to: "sessions#rfid_check_webhook", as: :rfid_check_webhook
  post "/rfid_login/submit_pin", to: "sessions#rfid_submit_pin", as: :rfid_submit_pin
  delete "/logout", to: "sessions#destroy"
  match "/auth/:provider/callback", to: "sessions#create", via: %i[get post]
  get "/auth/failure", to: "sessions#failure"

  # Link workspace Slack account to member profile (OIDC; not Member Zone login — Authentik only for login)
  get "/slack/link", to: "slack_account_links#new", as: :slack_link_start
  get "/slack/link/callback", to: "slack_account_links#callback", as: :slack_link_callback

  # Login links
  post "/login_link/request", to: "login_links#request_link", as: :request_login_link
  get  "/login_link/:token", to: "login_links#authenticate", as: :login_link_authenticate
  get  "/profile/login_link", to: "login_links#show", as: :login_link
  post "/profile/login_link/regenerate", to: "login_links#regenerate", as: :login_link_regenerate
  get  "/profile/notifications", to: "notification_preferences#show", as: :notification_preferences
  patch "/profile/notifications", to: "notification_preferences#update"
  post "/profile/notifications/opt_out", to: "notification_preferences#opt_out", as: :notification_preferences_opt_out
  get  "/notifications/:token", to: "notification_preferences#show", as: :token_notification_preferences
  patch "/notifications/:token", to: "notification_preferences#update"
  post "/notifications/:token/opt_out", to: "notification_preferences#opt_out", as: :token_notification_preferences_opt_out
  get  "/apply/notifications/:token/opt-out", to: "applicant_notification_opt_outs#show", as: :applicant_notification_opt_out
  post "/apply/notifications/:token/opt-out", to: "applicant_notification_opt_outs#create"

  post "/webhooks/:slug", to: "webhooks#receive", as: :webhook_receive

  # No-login parking permit form reached from a device-issued email link.
  get   "/parking_permit/:token", to: "parking_permit_forms#show", as: :parking_permit_form
  patch "/parking_permit/:token", to: "parking_permit_forms#update"
  get   "/parking_permit/:token/pdf", to: "parking_permit_forms#pdf", as: :parking_permit_form_pdf

  # No-login page reached from a parking arrival reminder. The link itself does not clear anything.
  get  "/parking_clear/:token", to: "parking_clearances#show", as: :parking_clearance
  post "/parking_clear/:token", to: "parking_clearances#create"

  # Member-reported cancellation. The email link does not sign anyone in, and opening it
  # does not cancel anything — mail scanners follow links. The profile button is the signed-in path.
  get  "/membership/cancel/:token", to: "membership_cancellations#show", as: :membership_cancellation
  post "/membership/cancel/:token", to: "membership_cancellations#create"
  post "/profile/membership/cancel", to: "membership_cancellations#create", as: :cancel_my_membership

  # Impersonation
  post "/impersonate/:user_id", to: "impersonations#create", as: :impersonate_user, constraints: { user_id: /[^\/]+/ }
  delete "/impersonate", to: "impersonations#destroy", as: :stop_impersonation

  resources :messages, only: %i[index show create destroy] do
    member do
      patch :mark_unread
      post :restore
    end
  end
  resources :training_requests, only: %i[new create edit update] do
    member do
      post :mark_trained
      post :dismiss
      post :close
    end
  end

  # Member-facing catalog of training topics
  get '/training',      to: 'training_catalog#index', as: :training_catalog
  post '/training/public_view', to: 'training_catalog#toggle_public_view', as: :training_catalog_public_view
  get '/training/record', to: 'trainings#record', as: :record_training
  post '/training/record', to: 'trainings#create_bulk'
  get '/training/:id',  to: 'training_catalog#show',  as: :training_catalog_topic, constraints: { id: /\d+/ }
  post '/training/:id/contact', to: 'training_catalog#contact', as: :training_catalog_topic_contact,
                                constraints: { id: /\d+/ }
  post '/training/:id/contact_trainers', to: 'training_catalog#contact_trainers',
                                         as: :training_catalog_topic_contact_trainers, constraints: { id: /\d+/ }
  resources :member_parking_permits, only: %i[new create show edit update] do
    collection do
      get :member_search
    end
    member do
      patch :close
      post :request_clearance
      post :add_note
      post :print_notice
    end
  end

  resources :users, only: [:index, :show, :new, :create, :edit, :update, :destroy], constraints: { id: /[^\/]+/ } do
    member do
      post :activate
      post :deactivate
      post :enable_emergency_active_override
      post :clear_emergency_active_override
      post :ban
      post :unban
      post :mark_deceased
      post :record_cancellation
      post :mark_sponsored
      post :unmark_sponsored
      post :sync_to_authentik
      post :sync_from_authentik
      post :unlink_slack
      post :unlink_authentik
      post :unlink_sheet
      post :mark_help_seen
      post :pause_key_access
      post :resume_key_access
    end
    collection do
      post :sync
      post :sync_all_to_authentik
      post :toggle_authentik_sync_inactive_as_active
    end
    resources :user_links, only: [:create, :update, :destroy]
  end

  resources :rfids, only: [:new, :create, :destroy] do
    member do
      get :sync_prompt
    end
  end
  resources :invitations, only: [:index, :new, :create] do
    post :cancel, on: :member
  end

  # Member profile setup wizard (non-admin)
  get  "/profile/setup",            to: "profile_setup#basic_info",       as: :profile_setup
  post "/profile/setup",            to: "profile_setup#save_basic_info",  as: :profile_setup_save_basic
  get  "/profile/setup/visibility", to: "profile_setup#visibility",       as: :profile_setup_visibility
  post "/profile/setup/visibility", to: "profile_setup#save_visibility",  as: :profile_setup_save_visibility
  get  "/profile/setup/optional",   to: "profile_setup#optional_info",    as: :profile_setup_optional
  post "/profile/setup/optional",   to: "profile_setup#save_optional_info", as: :profile_setup_save_optional
  get    "/profile/setup/links",                    to: "profile_setup#links",           as: :profile_setup_links
  post   "/profile/setup/links",                    to: "profile_setup#add_link",        as: :profile_setup_add_link
  delete "/profile/setup/links/:link_id",           to: "profile_setup#remove_link",     as: :profile_setup_remove_link
  get    "/profile/setup/interests",                to: "profile_setup#interests",          as: :profile_setup_interests
  post   "/profile/setup/interests/suggest",        to: "profile_setup#suggest_interest",   as: :profile_setup_suggest_interest
  post   "/profile/setup/interests/:id/add",        to: "profile_setup#add_interest",       as: :profile_setup_add_interest
  delete "/profile/setup/interests/:id/remove",     to: "profile_setup#remove_interest",    as: :profile_setup_remove_interest

  # Member onboarding wizard
  get  "/onboard",              to: "onboarding#member_info",      as: :onboard
  post "/onboard",              to: "onboarding#create_member",    as: :onboard_create
  get  "/onboard/:id/payment",  to: "onboarding#payment",         as: :onboard_payment, constraints: { id: /[^\/]+/ }
  post "/onboard/:id/payment",  to: "onboarding#save_payment",    as: :onboard_save_payment, constraints: { id: /[^\/]+/ }
  get  "/onboard/:id/access",   to: "onboarding#access",          as: :onboard_access, constraints: { id: /[^\/]+/ }
  post "/onboard/:id/rfid",     to: "onboarding#save_rfid",       as: :onboard_save_rfid, constraints: { id: /[^\/]+/ }
  post "/onboard/:id/training", to: "onboarding#save_training",   as: :onboard_save_training, constraints: { id: /[^\/]+/ }
  get  "/onboard/:id/mail",     to: "onboarding#mail",            as: :onboard_mail, constraints: { id: /[^\/]+/ }
  post "/onboard/:id/mail/:mail_id/approve", to: "onboarding#approve_mail", as: :onboard_approve_mail, constraints: { id: /[^\/]+/ }
  post "/onboard/:id/mail/:mail_id/reject",  to: "onboarding#reject_mail",  as: :onboard_reject_mail, constraints: { id: /[^\/]+/ }
  post "/onboard/:id/mail/approve_all",      to: "onboarding#approve_all_mail", as: :onboard_approve_all_mail, constraints: { id: /[^\/]+/ }
  post "/onboard/:id/mail/reject_all",       to: "onboarding#reject_all_mail",  as: :onboard_reject_all_mail, constraints: { id: /[^\/]+/ }

  resources :slack_users, only: [:index, :show] do
    collection do
      post :sync
      post :import_members
      post :import_analytics
    end
    member do
      post :link_user
      post :unlink_user
      post :toggle_dont_link
      post :create_member
    end
  end

  resources :authentik_users, only: [:index, :show] do
    collection do
      post :sync
    end
    member do
      post :link_user
      post :unlink_user
      post :accept_changes
      post :push_to_authentik
    end
  end

  # Authentik webhook configuration
  get "/settings/authentik_webhooks", to: "authentik_webhooks#index", as: :authentik_webhooks
  post "/settings/authentik_webhooks/setup", to: "authentik_webhooks#setup", as: :setup_authentik_webhooks
  delete "/settings/authentik_webhooks/teardown", to: "authentik_webhooks#teardown", as: :teardown_authentik_webhooks

  resources :sheet_entries, only: [:index, :show] do
    collection do
      post :sync
      post :sync_to_users
      get :test
    end
    member do
      post :sync_to_user
      post :unlink_user
    end
  end

  resources :paypal_payments, only: [:index, :show] do
    collection do
      post :sync
      get :test
      get :export
      post :import
      get :unmatched_subjects
    end
    member do
      post :link_user
      post :unlink
      post :toggle_dont_link
      post :create_member
    end
  end

  get 'recharge_unmatched', to: 'recharge_unmatched#index', as: :recharge_unmatched
  post 'recharge_unmatched/link', to: 'recharge_unmatched#link', as: :link_recharge_unmatched

  resources :recharge_payments, only: [:index, :show] do
    collection do
      post :sync
      get :test
      get :export
      post :import
    end
    member do
      post :link_user
      post :unlink
      post :toggle_dont_link
      post :create_member
    end
  end

  resources :cash_payments, only: [:index, :show, :new, :create, :edit, :update, :destroy]

  resources :payment_events, only: [:index]

  resources :kofi_payments, only: [:index, :show] do
    collection do
      get :export
      post :import
      post :import_csv
    end
    member do
      post :link_user
    end
  end

  resources :journals, only: [:index]

  # Training members
  get '/train', to: redirect('/training/record'), as: :train_member
  post "/train/:user_id/add/:topic_id", to: "trainings#add_training", as: :add_training
  delete "/train/:user_id/remove/:topic_id", to: "trainings#remove_training", as: :remove_training
  post "/train/:user_id/trainer/:topic_id", to: "trainings#add_trainer_capability", as: :add_trainer_capability
  delete "/train/:user_id/trainer/:topic_id", to: "trainings#remove_trainer_capability", as: :remove_trainer_capability

  resources :access_logs, only: [:index] do
    collection do
      post :import
      post :upload
    end
    member do
      post :link_user
      post :create_member
    end
  end

  get "/search", to: "search#index", as: :search
  # Chatbot vocabulary. Signed-in members, or RAG_TOKEN as ?token= or a bearer header.
  # The secret is checked only in RagController. See docs/rag.md.
  get "/rag.json", to: "rag#index"
  get "/rag", to: "rag#index", defaults: { format: :json }

  get "/settings", to: "settings#index", as: :settings
  resources :roles, except: [:show] do
    collection do
      get :export
      get :import
      post :import, action: :run_import, as: :run_import
    end
  end
  resources :training_topics, only: [:index, :create, :edit, :update, :destroy] do
    member do
      delete :revoke_training
      delete :revoke_trainer_capability
    end
    resources :links, controller: 'training_topic_links', only: [:create, :update, :destroy]
    post 'trainees/:user_id/pause', to: 'training_pauses#create', as: :pause_training
    delete 'trainees/:user_id/pause', to: 'training_pauses#destroy', as: :resume_training
    resources :topic_roles, controller: 'training_topic_roles', only: [:create, :destroy]
    resource :enforcement, controller: 'training_topic_enforcements', only: [:update]
    resource :agreement, controller: 'training_agreements', only: %i[show new create edit update destroy] do
      resources :items, only: [] do
        resource :acknowledgement, only: %i[create destroy], controller: 'training_agreement_acknowledgements'
      end
    end
  end
  # No :new — plans are created from the index, and an unimplemented route was the one
  # action neither privilege filter covered.
  resources :membership_plans, except: [:new] do
    collection do
      get :manual_payments
      post :mark_dues_received
    end
  end
  resources :add_ons, except: %i[new show] do
    resources :units, only: %i[create update], controller: 'add_on_units'
  end
  resources :user_add_ons, only: %i[index new create edit update] do
    collection do
      get :export
    end
    member do
      post :approve
      post :decline
      post :release
      post :recheck_payment
    end
  end
  resources :recharge_products, only: %i[index update]
  resources :recharge_subscriptions, only: [] do
    member do
      post :link
    end
  end
  resources :member_add_ons, only: %i[new create show] do
    member do
      post :release
    end
  end
  resources :rfid_readers, except: [:show] do
    collection do
      patch :update_facility_code
    end

    member do
      post :regenerate_key
    end
  end
  resources :interests, only: [:index, :new, :create, :edit, :update, :destroy], path: "settings/interests" do
    member do
      get  :members
      get  :merge_form
      post :merge
      post :approve
    end
    collection do
      post :seed
    end
  end

  resource :default_settings, only: [:show, :edit, :update], path: "settings/defaults" do
    get :map, on: :member
    get :edit_map, on: :member
    patch :update_map, on: :member
    get :branding, on: :member
    get :edit_branding, on: :member
    patch :update_branding, on: :member
    post :provision_core_groups, on: :member
    resources :core_groups, except: [:index] do
      member do
        post :add_user
        delete :remove_user
        post :sync_to_authentik
      end
    end
  end
  resource :membership_settings, only: [:show, :edit, :update], path: "settings/membership"
  resources :reminder_settings, only: [:index, :show, :update], path: "settings/reminders", param: :key do
    member do
      post :send_now
    end
  end
  resources :email_notification_opt_outs, only: %i[index destroy], path: "settings/email-opt-outs"
  resources :ai_providers, except: [:show], path: "settings/ai-providers"
  resources :ai_ollama_profiles, only: [:index, :edit, :update], path: "settings/ai-services" do
    collection do
      post :check_health_now
    end
  end
  resources :incoming_webhooks, only: [:index, :edit, :update], path: "settings/incoming_webhooks" do
    collection do
      get :random_slug
      post :seed
    end
  end
  
  resources :email_templates, only: [:index, :show, :edit, :update] do
    member do
      match :preview, via: %i[get post]
      post :toggle
      post :test_send
      post :rewrite_with_ai
      post :mark_reviewed
      post :mark_needs_review
    end
    collection do
      post :seed
    end
  end

  get "/settings/mail_log", to: "mail_log#index", as: :mail_log
  get "/settings/mail_log/:id", to: "mail_log#show", as: :mail_log_entry

  resources :queued_mails, only: [:index, :show, :edit, :update] do
    member do
      post :approve
      post :reject
      post :regenerate
      post :rewrite_with_ai
      post :retry_delivery, as: :retry
    end
    collection do
      post :approve_all
      post :reject_all
    end
  end

  resources :text_fragments, only: [:index, :show, :edit, :update] do
    member do
      post :sync_from_url
    end
    collection do
      post :seed
      post :sync_all_from_urls
    end
  end

  resources :documents do
    member do
      get :download
    end
  end

  resources :payment_processors, only: [:index, :show, :edit, :update] do
    member do
      post :toggle
      post :refresh_stats
      post :check_webhooks
    end
    collection do
      post :refresh_all
      post :seed
    end
  end

  resources :member_sources, only: [:index, :show, :edit, :update] do
    member do
      post :toggle
      post :refresh_stats
    end
    collection do
      post :refresh_all
      post :seed
    end
  end

  resources :audit_log_entries, only: %i[index show] do
    member { patch :explain }
  end

  resources :audit_log_sources do
    member do
      post :toggle
      post :run
      post :preview
    end
    resources :audit_log_alert_rules, only: %i[create update destroy]
  end

  resources :credential_providers do
    member do
      post :toggle
      post :check_health
      post :refresh_schema
      post :revoke_all
    end
  end

  resources :api_tokens, only: %i[index new create] do
    member do
      post :renew
      post :suspend
      post :resume
      post :revoke
    end
  end
  resources :managed_api_tokens, path: 'settings/api_tokens', only: %i[index new create edit update] do
    collection { patch :lifetime }
  end

  resources :credentials, only: %i[index new create] do
    member do
      post :revoke
      post :rotate
    end
  end
  resources :issued_credentials, only: :index

  resources :access_controllers do
    member do
      post :toggle
      post :sync
      post :run_verb
    end
    collection do
      post :sync_all
      post :toggle_sync_inactive
      get :recent_logs
    end
  end


  resources :announcers, path: 'settings/announcers' do
    member do
      post :toggle
      post :test
    end
    collection do
      patch :update_arrival_locations
      patch :update_inactive_members
    end
  end

  resources :access_controller_types, only: [:index, :new, :create, :edit, :update, :destroy] do
    member do
      post :toggle
      post :probe
    end
    collection do
      get :export_users
    end
  end
  
  resources :incident_reports do
    member do
      post :add_link
      delete 'links/:link_id', action: :remove_link, as: :remove_link
      delete 'photos/:photo_id', action: :remove_photo, as: :remove_photo
      get :download_pdf
      get 'photos/:photo_id/download', action: :download_photo, as: :download_photo
    end
  end

  resources :parking_notices do
    member do
      post :clear
      post :add_note
      get :download_pdf
      post :print_notice
      delete 'photos/:photo_id', action: :remove_photo, as: :remove_photo
      get 'photos/:photo_id/download', action: :download_photo, as: :download_photo
    end
  end

  resources :rooms, path: 'settings/rooms'

  resources :application_form_pages, path: 'settings/application_form' do
    collection do
      patch :update_application_flow
    end
    resources :application_form_questions, only: %i[new create edit update destroy]
  end

  resources :membership_applications, only: %i[index show] do
    collection do
      post :import
      post 'initiated/:id/extend/:duration', to: 'membership_applications#extend_initiated_application',
                                             as: :extend_initiated
      post 'initiated/:id/resend', to: 'membership_applications#resend_initiated_application',
                                   as: :resend_initiated
    end
    member do
      post :approve
      post :reject
      post :delay_for_review
      post :mark_needs_review
      post :link_user
      post :unlink_user
      post :vote_ai_feedback
      post :save_tour_feedback
      post :vote_acceptance
    end
  end

  resources :printers, path: 'settings/printers' do
    collection do
      post :check_health_now
    end

    member do
      post :test_print
    end
  end

  get "/reports", to: "reports#index", as: :reports
  post "/reports/update_user", to: "reports#update_user", as: :reports_update_user
  get "/reports/charts", to: "reports#charts", as: :reports_charts
  # Bookmarks and links from before reports became their own pages.
  get "/reports/:key/all", to: redirect { |params, _req| "/reports/#{params[:key]}" }
  get "/reports/:key", to: "reports#show", as: :report
  get "/member-map", to: "member_maps#show", as: :member_map
  get "/api/users/search", to: "api/users#search", as: :api_users_search

  # Token-authenticated API. docs/api/openapi.yaml is the reference; docs/api.md the guide.
  get '/llms.txt', to: 'api_docs#llms_index', as: :llms_txt
  get '/api/docs', to: 'api_docs#reference', as: :api_docs
  namespace :api do
    namespace :v1 do
      get 'openapi.json', to: 'specs#show', as: :openapi, defaults: { format: :json }
      get 'llms-full.txt', to: '/api_docs#llms_full', as: :llms_full
      get 'me', to: 'me#show'
      resources :members, only: %i[index show], constraints: { id: /\d+/ }

      namespace :parking do
        resources :notices, only: %i[index show create update] do
          member do
            post :clear
            post :notes
            get :pdf
            post :print
          end
          resources :photos, only: %i[show create destroy]
        end
        resources :printers, only: :index
        resources :permit_requests, only: :create
      end

      namespace :me do
        namespace :parking do
          resources :notices, only: %i[index show create update] do
            member do
              post :close
              post :request_clearance
              post :notes
              get :pdf
              post :print
            end
            resources :photos, only: %i[show create destroy]
          end
        end
      end
      match '*path', to: 'errors#not_found', via: :all
    end
  end
  
  require 'sidekiq/web'
  mount Sidekiq::Web => '/goh7zeeNiezoozaingothu4'

  # Staging only: view emails captured instead of being sent (letter_opener_web).
  # Restrict /letter_opener at the reverse proxy or add auth if exposed.
  mount LetterOpenerWeb::Engine, at: '/letter_opener' if Rails.env.staging?
  
  resources :applications do
    resources :application_groups, except: [:index] do
      member do
        post :add_user
        delete :remove_user
        post :sync_to_authentik
      end
    end
  end
end
