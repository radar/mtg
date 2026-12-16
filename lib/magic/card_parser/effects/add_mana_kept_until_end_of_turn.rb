# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "add {R}{R}{R}{G}{G}{G}. Until end of turn, you don't lose this mana as steps and phases end." (Savage
      # Ventmaw's attack trigger). A bare "Add {G}." isn't parsed here: it would turn "{T}: Add {G}." into a non-mana activated
      # ability (the mana-ability rules handle those).
      class AddManaKeptUntilEndOfTurn < Data.define(:mana, :keep_until_eot)
        include Effect

        LINE = /\AAdd (?<mana>(?:\{[WUBRGC]\})+)\. Until end of turn, you don't lose this mana as steps and phases end\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(mana: ManaCost.parse(m[:mana]), keep_until_eot: true)
        end

        def resolve_call
          method = keep_until_eot ? "add_mana_until_end_of_turn" : "add_mana"
          "controller.#{method}(#{mana.map { |color, amount| "#{color}: #{amount}" }.join(', ')})"
        end
      end
    end
  end
end
