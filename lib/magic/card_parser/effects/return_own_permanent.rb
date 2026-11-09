# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Return a creature you control to its owner's hand." (not targeted, not optional) ->
      # `return_own_permanent("Creature")`.
      class ReturnOwnPermanent < Data.define(:type)
        include Effect

        LINE = /\AReturn an? (?<type>creature|artifact|enchantment|land) you control to its owner's hand\.?\z/i

        def self.parse(text)
          new(type: $~[:type].capitalize) if LINE.match(text)
        end

        def resolve_call = "return_own_permanent(#{type.inspect})"
      end
    end
  end
end
