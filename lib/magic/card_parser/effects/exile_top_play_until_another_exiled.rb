# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Exile the top card of your library. You may play it until you exile another card with ~." (Unstable Amulet)
      # The permission is linked to the source permanent, so exiling its next card ends the old one.
      class ExileTopPlayUntilAnotherExiled < Data.define
        include Effect

        LINE = /\AExile the top card of your library\. You may play it until you exile another card with (?:~|this \w+)\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def resolve_call
          <<~RUBY.chomp
            card = controller.library.first
            if card
              exile_target card
              game.play_permissions.grant_until_another_exiled_with(card:, player: controller, permanent: source)
            end
          RUBY
        end
      end
    end
  end
end
