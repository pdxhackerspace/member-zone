class EmailTemplate
  # Sample values for the add-on templates; see PreviewVariables for why every variable needs one.
  module AddOnPreviewVariables
    module_function

    def all
      {
        add_on_name: 'Locker',
        add_on_identifier: 'B-12',
        add_on_member_name: 'Jane Member',
        add_on_cost: 'Free',
        add_ons_url: "#{ENV.fetch('APP_BASE_URL', 'http://localhost:3000')}/user_add_ons"
      }
    end
  end
end
