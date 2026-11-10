# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Discover X, where X is that spell's mana value." (Monstrous Vortex): only meaningful inside a spell-cast
      # trigger, where `spell` is the cast spell.
      class DiscoverSpellManaValue < Data.define
        include Effect

        LINE = /\ADiscover X, where X is that spell's mana value\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def resolve_call = "Choice::Discover.perform(actor: actor, value: spell.mana_value)"
      end
    end
  end
end
