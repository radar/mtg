module Magic
  module Abilities
    module Static
      class TypeGrant < StaticAbility
        layer 4

        attr_reader :source, :applicable_targets

        def self.type_grants(*keywords)
          define_method(:type_grants) do
            source.is_a?(Permanent) ? keywords.map { source.printed_word(_1) } : keywords
          end
        end

        def applies_to?(target)
          applicable_targets.include?(target)
        end
      end
    end
  end
end
