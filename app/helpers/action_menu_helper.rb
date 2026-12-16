# Overflow actions for a page header or a table row.
#
# Callers hand over every entry they might show. Entries skipped with a postfix `if`, a nil
# label, or `if: false` are dropped, and so are headers and dividers left with nothing under
# them. What renders then depends on how many real entries remain:
#
#   0                  nothing
#   1                  one button, at every width
#   2..inline_up_to    buttons from `md` up, a ⋯ menu below it
#   more               a ⋯ menu at every width
#
# `inline_up_to` defaults to 3 (a page header). A table row passes 1, so two actions stay in
# the menu: a row shows at most one bare button. Destructive entries are `btn-outline-danger`
# and come last in the inline row.
module ActionMenuHelper
  include Controls

  def action_menu(inline_up_to: 3, fixed: false, aria_label: 'More actions', html: {})
    builder = Builder.new
    yield builder
    entries = builder.entries
    return if entries.none?(&:real?)

    render 'shared/action_menu',
           entries: entries,
           mode: action_menu_mode(entries, inline_up_to),
           fixed: fixed,
           aria_label: aria_label,
           html: html
  end

  def action_menu_mode(entries, inline_up_to)
    count = entries.count(&:real?)
    return :single if count <= 1
    return :menu if count > inline_up_to

    :responsive
  end

  # Danger goes last in the button row. The menu keeps the order the caller wrote, so a
  # section header still sits over the entries it introduced.
  def action_menu_inline_entries(entries)
    real = entries.select(&:real?)
    real.reject(&:danger) + real.select(&:danger)
  end

  def action_menu_inline_group(entries)
    ordered = action_menu_inline_entries(entries)
    safe_join(ordered.map { |entry| action_menu_inline_entry(entry, ordered) })
  end

  def action_menu_inline_entry(entry, ordered)
    content = action_menu_control(entry, :inline)
    options = action_menu_key_attrs(entry)
    options[:class] = 'ms-2' if action_menu_danger_gap?(entry, ordered)
    return content if options.empty?

    tag.span(content, **options)
  end

  def action_menu_list_item(entry)
    return tag.li(tag.h6(entry.label, class: 'dropdown-header')) if entry.header?
    return tag.li(tag.hr(class: 'dropdown-divider')) if entry.divider?

    tag.li(action_menu_control(entry, :menu), **action_menu_key_attrs(entry))
  end

  private

  def action_menu_danger_gap?(entry, ordered)
    index = ordered.index(entry)
    index.positive? && entry.danger && !ordered[index - 1].danger
  end

  def action_menu_key_attrs(entry)
    return {} if entry.action_key.blank?

    { data: { action_key: entry.action_key } }
  end
end
