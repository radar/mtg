# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Draw X cards. If X is 10 or more, instead shuffle your graveyard into your library, draw X cards, untap up to
      # five lands, and you have no maximum hand size for the rest of the game." (Finale of Revelation). X is the
      # spell's X. The lands (anyone's) are picked by an `UntapLandsChoice` (`resolve!(targets: [...])`, up to five);
      # "no maximum hand size for the rest of the game" is an emblem, like Tamiyo's.
      class FinaleOfRevelation < Data.define
        include Effect

        LINE = /\ADraw X cards\. If X is 10 or more, instead shuffle your graveyard into your library, draw X cards, untap up to five lands, and you have no maximum hand size for the rest of the game\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def uses_x? = true

        def definitions
          <<~RUBY
            class UntapLandsChoice < Magic::Choice::Targeted
              def targets? = false
              def choices = battlefield.lands
              def choice_amount = 0..5

              def resolve!(targets:)
                raise ArgumentError, "choose up to five lands" if targets.size > 5 || targets.any? { !choices.include?(_1) }

                targets.each(&:untap!)
              end
            end

            class NoMaximumHandSizeEmblem < Magic::Emblem
              def no_maximum_hand_size? = true
            end
          RUBY
        end

        def resolve_call
          <<~RUBY.chomp
            if value_for_x >= 10
              [*controller.graveyard.cards].each { _1.move_zone!(to: controller.library) }
              controller.shuffle!
              draw_cards(value_for_x)
              game.add_emblem(NoMaximumHandSizeEmblem.new(game: game, owner: controller))
              game.choices.add(UntapLandsChoice.new(actor: #{THIS})) if battlefield.lands.any?
            else
              draw_cards(value_for_x)
            end
          RUBY
        end
      end
    end
  end
end
