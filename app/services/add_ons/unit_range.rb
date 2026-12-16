module AddOns
  # Adds one unit, or every integer in a range such as "1-40" or "1–40".
  class UnitRange
    RANGE = /\A\s*(\d+)\s*[-–—]\s*(\d+)\s*\z/
    MAX_SPAN = 500

    def self.call(add_on, raw)
      new(add_on, raw).call
    end

    def initialize(add_on, raw)
      @add_on = add_on
      @raw = raw.to_s
    end

    def call
      return failure('Enter a label or a range such as 1-40.') if @raw.strip.blank?
      return create_one(@raw.strip) unless (match = @raw.match(RANGE))

      create_range(*match.captures.map(&:to_i))
    end

    private

    def create_range(first, last)
      return failure('That range is empty.') if last < first
      return failure('Add at most 500 units at a time.') if (last - first) >= MAX_SPAN

      AddOnUnit.transaction do
        (first..last).each { |number| save_unit!(number.to_s) }
      end
      true
    end

    def create_one(label)
      save_unit!(label)
      true
    end

    def save_unit!(label)
      unit = @add_on.add_on_units.where('LOWER(label) = ?', label.downcase).first
      unit ||= @add_on.add_on_units.build(label: label)
      unit.active = true
      unit.save!
    end

    def failure(message)
      @add_on.errors.add(:base, message)
      false
    end
  end
end
