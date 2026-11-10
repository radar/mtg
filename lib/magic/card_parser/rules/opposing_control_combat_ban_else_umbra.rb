# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "As long as another player controls enchanted creature, it can't attack or block. Otherwise, ~ has umbra armor."
      # (Dog Umbra) The engine asks the Aura card `forbids_enchanted_combat?` (see `Permanent#enchanted_combat_forbidden?`)
      # and `umbra_armor?`.
      class OpposingControlCombatBanElseUmbra < Data.define
        include Rule

        LINE = /\AAs long as another player controls enchanted creature, it can't attack or block\. Otherwise, ~ has umbra armor\.?\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = %i[aura]

        def body_source
          <<~RUBY
            def forbids_enchanted_combat?(host, aura) = host.controller != aura.controller

            def umbra_armor?(host, aura) = host.controller == aura.controller
          RUBY
        end
      end
    end
  end
end
