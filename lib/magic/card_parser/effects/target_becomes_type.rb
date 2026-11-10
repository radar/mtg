# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "It becomes an Angel in addition to its other types." (Guide of Souls): an earlier target gains the creature
      # type for good, with no duration.
      class TargetBecomesType < Data.define(:type)
        include Effect

        LINE = /\A(?:It|That creature) becomes an? (?<type>[A-Z][\w-]*) in addition to its other types\.?\z/

        def self.parse(text)
          new(type: $~[:type]) if (m = LINE.match(text)) && Types::Creatures.values.include?(m[:type])
        end

        def target_choices = nil
        def earlier_target? = true

        def resolve_call = "target.add_types(T::Creatures[#{type.inspect}], until_eot: false)"
      end
    end
  end
end
