module ActionMenuHelper
  # Turns one entry into a link, a submit button, a modal trigger, or a disabled stand-in.
  module Controls
    private

    def action_menu_control(entry, mode)
      return action_menu_disabled(entry, mode) if entry.disabled

      case entry.kind
      when :item then action_menu_link(entry, mode)
      when :modal then action_menu_modal(entry, mode)
      else action_menu_submit(entry, mode)
      end
    end

    def action_menu_disabled(entry, mode)
      if mode == :menu
        tag.span(entry.label, class: "#{action_menu_menu_class(entry)} disabled", title: entry.title.presence)
      else
        button_tag(entry.label, type: 'button', disabled: true, title: entry.title.presence,
                                class: action_menu_button_class(entry))
      end
    end

    def action_menu_link(entry, mode)
      link_to(entry.label, entry.url, action_menu_link_options(entry, mode))
    end

    def action_menu_link_options(entry, mode)
      options = action_menu_tag_options(entry, mode)
      data = action_menu_link_data(entry)
      options[:data] = data if data
      options
    end

    def action_menu_link_data(entry)
      data = (entry.data || {}).dup
      data[:turbo] = false if entry.turbo == false
      data.presence
    end

    def action_menu_modal(entry, mode)
      data = { bs_toggle: 'modal', bs_target: entry.target }.merge(entry.data || {})
      button_tag(entry.label, action_menu_tag_options(entry, mode).merge(type: 'button', data: data))
    end

    def action_menu_submit(entry, mode)
      options = action_menu_tag_options(entry, mode)
      options[:method] = entry.http_method if entry.http_method
      options[:params] = entry.params if entry.params
      options[:form] = action_menu_form(entry, mode)
      options[:data] = action_menu_submit_data(entry)
      options[:onclick] = 'return confirm(this.dataset.confirmMessage);' if action_menu_native_confirm?(entry)
      button_to(entry.label, entry.url, options.compact)
    end

    def action_menu_form(entry, mode)
      form = {}
      form[:class] = 'd-block' if mode == :menu
      form[:data] = { turbo: false } if entry.turbo == false
      form.presence
    end

    # Turbo ignores data-turbo-confirm on a form that has opted out of Turbo, so that case
    # falls back to the browser confirm the rest of the page already uses.
    def action_menu_native_confirm?(entry)
      entry.turbo == false && entry.confirm.present?
    end

    def action_menu_submit_data(entry)
      data = (entry.data || {}).dup
      if action_menu_native_confirm?(entry)
        data[:confirm_message] = entry.confirm
      elsif entry.confirm.present?
        data[:turbo_confirm] = entry.confirm
      end
      data.presence
    end

    def action_menu_tag_options(entry, mode)
      options = { class: action_menu_class(entry, mode) }
      options[:title] = entry.title if entry.title.present?
      options
    end

    def action_menu_class(entry, mode)
      mode == :menu ? action_menu_menu_class(entry) : action_menu_button_class(entry)
    end

    def action_menu_button_class(entry)
      entry.danger ? 'btn btn-outline-danger btn-sm' : 'btn btn-outline-secondary btn-sm'
    end

    def action_menu_menu_class(entry)
      entry.danger ? 'dropdown-item text-danger' : 'dropdown-item'
    end
  end
end
