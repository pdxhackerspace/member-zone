module TrainingAgreements
  # Applies the edit form. Managers may change status, the required flag, grace, and whether
  # trainers can edit. Anyone else who can edit is limited to sections and items; a forged
  # settings change is rejected rather than ignored.
  class Editor
    SETTING_KEYS = %i[status required grace_period_days trainers_can_edit].freeze

    def initialize(agreement:, user:, params:)
      @agreement = agreement
      @params = params
      @access = Access.new(user)
    end

    attr_reader :agreement

    def settings_rejected?
      return false if @access.manage?(@agreement.training_topic)
      return false unless settings_differ?

      @agreement.errors.add(:base, 'Only the people who manage this agreement can change those settings.')
      true
    end

    def adding?
      @params[:add_section].present? || @params[:add_item].present?
    end

    def apply_structure!
      @agreement.assign_attributes(content_attributes)
      add_section! if @params[:add_section].present?
      add_item! if @params[:add_item].present?
      move!
      renumber!
    end

    private

    def content_attributes
      attrs = @params[:training_agreement]
      return {} if attrs.blank?
      return attrs if @access.manage?(@agreement.training_topic)

      attrs.except(*SETTING_KEYS, *SETTING_KEYS.map(&:to_s))
    end

    def settings_differ?
      attrs = @params[:training_agreement]
      return false if attrs.blank?

      SETTING_KEYS.any? { |key| attrs.key?(key) && setting_value(key, attrs[key]) != @agreement.public_send(key) }
    end

    def setting_value(key, value)
      case key
      when :required, :trainers_can_edit
        ActiveModel::Type::Boolean.new.cast(value)
      when :grace_period_days
        value.to_i
      else
        value.to_s
      end
    end

    def add_section!
      @agreement.sections.build(position: @agreement.sections.size)
    end

    def add_item!
      section = @agreement.ordered_sections[@params[:add_item].to_i]
      return unless section

      section.items.build(position: section.items.size, body_html: '')
    end

    def move!
      if (match = @params[:move].to_s.match(/\Asection:(\d+):(up|down)\z/))
        swap(@agreement.ordered_sections, match[1].to_i, match[2])
      elsif (match = @params[:move].to_s.match(/\Aitem:(\d+):(\d+):(up|down)\z/))
        section = @agreement.ordered_sections[match[1].to_i]
        swap(section.ordered_items, match[2].to_i, match[3]) if section
      end
    end

    def swap(records, index, direction)
      offset = direction == 'up' ? -1 : 1
      neighbor = index + offset
      return if index.negative? || neighbor.negative? || neighbor >= records.size

      reordered = records.dup
      reordered[index], reordered[neighbor] = reordered[neighbor], reordered[index]
      reordered.each_with_index { |record, position| record.position = position }
    end

    def renumber!
      @agreement.ordered_sections.each_with_index { |section, index| section.position = index }
      @agreement.sections.each do |section|
        section.ordered_items.each_with_index { |item, index| item.position = index }
      end
    end
  end
end
