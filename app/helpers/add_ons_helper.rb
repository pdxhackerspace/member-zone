module AddOnsHelper
  def add_on_payment_tag(user_add_on)
    return tag.span('Complimentary', class: 'text-secondary') if user_add_on.complimentary?

    case user_add_on.payment_status
    when 'paid'
      tag.span(class: 'text-secondary') do
        safe_join([tag.span(nil, class: 'status-dot status-success me-1', title: 'Paid'), 'Paid'])
      end
    when 'unpaid'
      tag.span('Unpaid', class: 'badge text-bg-warning-subtle')
    when 'lapsed'
      tag.span('Payment stopped', class: 'badge text-bg-danger-subtle')
    else
      tag.span(class: 'text-secondary') do
        safe_join([tag.span(nil, class: 'status-dot status-muted me-1', title: 'Not tracked'), 'Not tracked'])
      end
    end
  end

  def add_on_payment_chips(directory)
    UserAddOn::PAYMENT_STATUSES.map do |status|
      count = directory.payment_counts[status].to_i
      {
        label: status == 'lapsed' ? 'Payment stopped' : status.humanize,
        count: count,
        path: list_filter_path(:user_add_ons_path, :payment_status, status),
        active: directory.payment_status == status,
        variant: add_on_payment_chip_variant(status, count)
      }
    end
  end

  def add_on_payment_chip_variant(status, count)
    return if count.zero?

    { 'lapsed' => 'danger', 'unpaid' => 'warning' }[status]
  end

  def add_on_member_payment_line(user_add_on)
    {
      'paid' => 'Paid via Shopify',
      'unpaid' => 'Payment needed',
      'lapsed' => 'Payment stopped'
    }[user_add_on.payment_status]
  end

  def add_on_status_tag(user_add_on)
    case user_add_on.status
    when 'active'
      tag.span(nil, class: 'status-dot status-success', title: 'Active')
    when 'pending'
      tag.span('Pending', class: 'badge text-bg-warning-subtle')
    when 'declined'
      tag.span('Declined', class: 'badge text-bg-danger-subtle')
    else
      tag.span(user_add_on.status.humanize, class: 'badge text-bg-secondary-subtle')
    end
  end

  def add_ons_filter_path(overrides)
    query = request.query_parameters.except('page', 'format').merge(overrides.stringify_keys)
    user_add_ons_path(query.compact_blank)
  end

  def add_on_status_chip(directory, label, value, count)
    {
      label: label,
      count: count,
      path: add_ons_filter_path('status' => status_chip_value(directory, value)),
      active: directory.status == value,
      variant: (value == 'pending' && count.positive? ? 'warning' : nil)
    }
  end

  def add_on_category_chips(directory)
    directory.category_counts.keys.sort.map do |category|
      {
        label: category,
        count: directory.category_counts[category],
        path: list_filter_path(:user_add_ons_path, :category, category),
        active: directory.category == category
      }
    end
  end

  def add_on_choice_chips(directory, add_ons)
    add_ons.filter_map do |add_on|
      count = directory.add_on_counts[add_on.id].to_i
      next if count.zero? && directory.add_on_id.to_s != add_on.id.to_s

      {
        label: add_on.name,
        count: count,
        path: list_filter_path(:user_add_ons_path, :add_on_id, add_on.id),
        active: directory.add_on_id.to_s == add_on.id.to_s
      }
    end
  end

  def status_chip_value(directory, value)
    return (value == 'open' ? 'all' : nil) if directory.status == value

    value == 'open' ? nil : value
  end
end
