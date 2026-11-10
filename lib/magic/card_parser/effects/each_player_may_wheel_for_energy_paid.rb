# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Each player may exile their hand and draw a number of cards equal to the amount of {E} paid this way. If seven
      # or more {E} was paid this way, you may play cards you own exiled this way until the end of your next turn."
      # (Wheel of Potential). Follows `GainEnergyThenPayAny`, so it runs inside the pay choice and reads `energy_paid`.
      # Each player gets their own `ExileHandChoice` (you decide first; declining does nothing). Cards the caster owns
      # that were exiled this way get next-turn play permission when seven or more {E} was paid.
      class EachPlayerMayWheelForEnergyPaid < Data.define
        include Effect

        # Unanchored, so EffectList can keep the two sentences together when splitting a longer text.
        SPAN = /Each player may exile their hand and draw a number of cards equal to the amount of \{E\} paid this way\. If seven or more \{E\} was paid this way, you may play cards you own exiled this way until the end of your next turn\./i
        LINE = /\A#{SPAN}\z/

        def self.parse(text)
          new if LINE.match?(text)
        end

        def definitions
          <<~RUBY
            class ExileHandChoice < Magic::Choice::May
              def initialize(actor:, player:, amount:)
                @player = player
                @amount = amount
                super(actor: actor)
              end

              def chooser = @player

              def prompt = "Exile your hand and draw \#{@amount} cards?"

              def resolve!
                exiled = @player.hand.cards.to_a.dup
                exiled.each { exile_target(_1) }
                draw_cards(@amount, player: @player)
                return unless @player == controller && @amount >= 7

                exiled.select { _1.owner == controller && _1.zone&.exile? }.each do |card|
                  game.play_permissions.grant_until_end_of_next_turn(card:, player: controller)
                end
              end
            end
          RUBY
        end

        def resolve_call
          <<~RUBY.chomp
            [controller, *game.opponents(controller)].reverse.each do |player|
              game.add_choice(ExileHandChoice.new(actor: #{THIS}, player:, amount: energy_paid))
            end
          RUBY
        end
      end
    end
  end
end
