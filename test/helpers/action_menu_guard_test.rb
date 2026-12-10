require 'test_helper'

# A new ⋯ written by hand fails here. Selectors (the printer picker, the training pickers)
# and the labelled Import / export menu are the exceptions; everything else goes through
# action_menu, which refuses to render a menu of one.
class ActionMenuGuardTest < ActiveSupport::TestCase
  ALLOWLIST = %w[
    app/views/shared/_action_menu.html.erb
    app/views/shared/_printer_print_button.html.erb
    app/views/users/_tab_profile_admin.html.erb
    app/views/roles/index.html.erb
  ].freeze

  test 'overflow menus go through action_menu' do
    offenders = dropdown_views

    assert_empty offenders, "Hand-written overflow menus belong in action_menu:\n\n#{offenders.join("\n")}"
  end

  private

  def dropdown_views
    Rails.root.glob('app/views/**/*.erb').filter_map do |file|
      relative = Pathname(file).relative_path_from(Rails.root).to_s
      next if allowed?(relative)
      next unless File.read(file).match?(/data-bs-toggle=["']dropdown["']/)

      relative
    end
  end

  def allowed?(relative)
    relative.start_with?('app/views/layouts/') || ALLOWLIST.include?(relative)
  end
end
