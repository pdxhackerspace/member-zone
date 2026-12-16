module ActionMenuHelper
  # One row in an action menu. Headers and dividers are chrome; everything else is a control.
  Entry = Struct.new(
    :kind, :label, :url, :danger, :disabled, :action_key, :title,
    :http_method, :confirm, :turbo, :params, :target, :data,
    keyword_init: true
  ) do
    def real? = !header? && !divider?
    def header? = kind == :header
    def divider? = kind == :divider
  end

  # Collects entries from the view, drops the ones a privilege check skipped, and removes
  # headers and dividers that would sit over an empty section.
  class Builder
    def initialize
      @entries = []
    end

    def item(label, url = nil, **opts) = add(:item, label, url, opts)
    def button(label, url = nil, **opts) = add(:button, label, url, opts)
    def modal(label, target, **opts) = add(:modal, label, nil, opts.merge(target: target))
    def header(label) = add(:header, label, nil, {})
    def divider = add(:divider, nil, nil, {})

    def entries
      collapse_dividers(drop_orphan_dividers(drop_empty_headers(@entries)))
    end

    private

    def add(kind, label, url, opts)
      return if skip?(kind, label, opts)

      attrs = entry_attributes(opts)
      unknown = opts.keys
      raise ArgumentError, "unknown action menu options: #{unknown.join(', ')}" if unknown.any?

      @entries << Entry.new(kind: kind, label: label, url: url, **attrs)
    end

    def skip?(kind, label, opts)
      return true if kind != :divider && label.blank?
      return true if opts.key?(:if) && !opts.delete(:if)

      false
    end

    def entry_attributes(opts)
      {
        danger: opts.delete(:danger) || false,
        disabled: opts.delete(:disabled) || false,
        action_key: opts.delete(:action_key),
        title: opts.delete(:title),
        http_method: opts.delete(:method),
        confirm: opts.delete(:confirm),
        turbo: opts.delete(:turbo),
        params: opts.delete(:params),
        target: opts.delete(:target),
        data: opts.delete(:data) || {}
      }
    end

    # A header owns the controls up to the next header or divider. One with none is leftover
    # from a privilege check that removed every item in its section.
    def drop_empty_headers(entries)
      entries.each_with_index.filter_map do |entry, index|
        entry unless entry.header? && !header_has_item?(entries, index)
      end
    end

    def header_has_item?(entries, index)
      entries[(index + 1)..].each do |entry|
        return true if entry.real?
        return false if entry.header? || entry.divider?
      end
      false
    end

    def drop_orphan_dividers(entries)
      entries.each_with_index.filter_map do |entry, index|
        next if entry.divider? && !divider_between_items?(entries, index)

        entry
      end
    end

    def divider_between_items?(entries, index)
      entries.take(index).any?(&:real?) && entries.drop(index + 1).any?(&:real?)
    end

    def collapse_dividers(entries)
      entries.each_with_object([]) do |entry, kept|
        next if entry.divider? && (kept.empty? || kept.last.divider?)

        kept << entry
      end
    end
  end
end
