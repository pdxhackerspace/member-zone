class EmailTemplate
  # Sample values for the add-on templates; see PreviewVariables for why every variable needs one.
  module AddOnPreviewVariables
    module_function

    def all
      {
        add_on_name: 'Locker',
        add_on_identifier: 'B-12',
        add_on_member_name: 'Jane Member',
        add_on_cost: 'TBD',
        add_on_changes: "Locker number: B-12 → C-4\nCost: TBD → $25.00 / Monthly",
        add_on_changes_html: '<ul><li>Locker number: B-12 → C-4</li><li>Cost: TBD → $25.00 / Monthly</li></ul>',
        add_ons_url: "#{ENV.fetch('APP_BASE_URL', 'http://localhost:3000')}/user_add_ons",
        add_on_payment_link: 'https://example.com/pay/shelf'
      }
    end
  end
end
