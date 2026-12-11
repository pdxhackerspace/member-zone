class EmailTemplate
  # Sample clear-link values for the template editor preview. Delivery replaces these with a
  # real link; the preview must not mint one.
  module ParkingClearPreviewVariables
    module_function

    def all
      {
        parking_clear_html: '<p><a href="' \
                            "#{app_base_url}/parking_clear/preview\">Clear this permit</a></p>" \
                            '<p><strong>This button works until 24 hours after this is sent.</strong> ' \
                            'It opens a page where you confirm. It does not sign you in.</p>',
        parking_clear_text: "Clear this permit: #{app_base_url}/parking_clear/preview\n" \
                            'This button works until 24 hours after this is sent. ' \
                            'It opens a page where you confirm. It does not sign you in.',
        parking_clear_url: "#{app_base_url}/parking_clear/preview",
        parking_clear_deadline: '24 hours after this is sent'
      }
    end

    def app_base_url
      ENV.fetch('APP_BASE_URL', 'http://localhost:3000')
    end
  end
end
