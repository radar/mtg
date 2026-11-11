# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Until your next turn, prevent all damage that would be dealt to you." (Morningtide's Light): not targeted.
      # Uses `Player#prevent_all_damage_until_next_turn!`.
      class PreventDamageToYouUntilNextTurn
        include Effect

        LINE = /\AUntil your next turn, prevent all damage that would be dealt to you\.?\z/i

        def self.parse(text)
          new if LINE.match(text)
        end

        def resolve_call = "controller.prevent_all_damage_until_next_turn!"
      end
    end
  end
end
