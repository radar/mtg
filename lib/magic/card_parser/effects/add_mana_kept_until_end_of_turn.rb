# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "add {R}{R}{R}{G}{G}{G}. Until end of turn, you don't lose this mana as steps and phases end." (Savage
      # Ventmaw's attack trigger). The engine never empties mana pools between steps, so the second sentence needs
      # nothing. A bare "Add {G}." isn't parsed here: it would turn "{T}: Add {G}." into a non-mana activated
      # ability (the mana-ability rules handle those).
      class AddManaKeptUntilEndOfTurn < Data.define(:mana)
        include Effect

        LINE = /\AAdd (?<mana>(?:\{[WUBRGC]\})+)\. Until end of turn, you don't lose this mana as steps and phases end\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(mana: ManaCost.parse(m[:mana]))
        end

        def resolve_call
          "controller.add_mana(#{mana.map { |color, amount| "#{color}: #{amount}" }.join(', ')})"
        end
      end
    end
  end
end
