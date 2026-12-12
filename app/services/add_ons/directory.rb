module AddOns
  # The admin list of every holding. Pending and active are the default; other axes stack.
  class Directory
    OPEN_STATUSES = %w[pending active].freeze
    ORDER = "CASE user_add_ons.status WHEN 'pending' THEN 0 ELSE 1 END, add_ons.category ASC, " \
            "COALESCE(add_on_units.label, user_add_ons.identifier, '') ASC, user_add_ons.id ASC".freeze

    def initialize(params)
      @params = params
    end

    def relation
      filtered.order(Arel.sql(ORDER))
    end

    def status
      value = @params[:status].to_s
      return 'open' if value.blank? || value == 'open'
      return value if (UserAddOn::STATUSES + ['all']).include?(value)

      'open'
    end

    def category
      @params[:category].presence
    end

    def add_on_id
      @params[:add_on_id].presence
    end

    def inactive_members?
      @params[:membership].to_s == 'inactive'
    end

    def payment_status
      value = @params[:payment_status].to_s
      value if value.present? && UserAddOn::PAYMENT_STATUSES.include?(value)
    end

    def narrowed?
      status != 'open' || category.present? || add_on_id.present? || inactive_members? || payment_status.present?
    end

    def status_counts
      @status_counts ||= counts_without(:status).group('user_add_ons.status').count
    end

    def open_count
      OPEN_STATUSES.sum { |key| status_counts[key].to_i }
    end

    def all_count
      status_counts.values.sum
    end

    def category_counts
      @category_counts ||= counts_without(:category).group('add_ons.category').count
    end

    def add_on_counts
      @add_on_counts ||= counts_without(:add_on).group('user_add_ons.add_on_id').count
    end

    def inactive_count
      counts_without(:membership).merge(User.where(active: false)).count
    end

    def payment_counts
      @payment_counts ||= counts_without(:payment).group('user_add_ons.payment_status').count
    end

    def banner_label
      parts = []
      parts << status_label unless status == 'open'
      parts << payment_status.humanize if payment_status
      parts << category if category
      parts << AddOn.find_by(id: add_on_id)&.name if add_on_id
      parts << 'not an active member' if inactive_members?
      parts.compact.join(' · ')
    end

    private

    def status_label
      status == 'all' ? 'All statuses' : status.humanize
    end

    def base
      UserAddOn.joins(:add_on, :user).left_joins(:add_on_unit)
               .preload(:user, :add_on, :add_on_unit, :membership_plan, :recharge_subscription)
    end

    def filtered
      apply(base, except: nil)
    end

    def counts_without(axis)
      apply(base, except: axis).unscope(:order)
    end

    def apply(scope, except:)
      scope = apply_status(scope) unless except == :status
      scope = scope.where(add_ons: { category: category }) if category && except != :category
      scope = scope.where(add_on_id: add_on_id) if add_on_id && except != :add_on
      scope = scope.merge(User.where(active: false)) if inactive_members? && except != :membership
      scope = scope.where(payment_status: payment_status) if payment_status && except != :payment
      scope
    end

    def apply_status(scope)
      return scope.where(status: OPEN_STATUSES) if status == 'open'
      return scope if status == 'all'

      scope.where(status: status)
    end
  end
end
