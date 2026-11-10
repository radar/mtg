# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "When you cast ~, exile up to one target noncreature, nonland permanent an opponent controls with mana value 4 or
      # less. If you do, ~ gains "When ~ leaves the battlefield, target opponent draws a card."" (Thief of Existence).
      # The cast trigger offers the exile choice; exiling something flags the card (`opponent_draws_on_leaving`). The
      # flag follows the cast permanent only (CR 400.7), so the leaves trigger checks `actor.cast?`.
      class CastExileGainsOpponentDrawsOnLeaving < Data.define
        include Rule

        LINE = /\AWhen you cast ~, exile up to one target noncreature, nonland permanent an opponent controls with mana value 4 or less\. If you do, ~ gains "When ~ leaves the battlefield, target opponent draws a card\."\z/

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = %i[creature]

        def body_source
          <<~RUBY
            attr_accessor :opponent_draws_on_leaving

            class ExileChoice < Magic::Choice::Targeted
              def choices
                battlefield.not_controlled_by(controller).select do |permanent|
                  !permanent.creature? && !permanent.land? && permanent.mana_value <= 4
                end
              end

              def choice_amount = 0..1

              def resolve!(target:)
                exile_target(target)
                actor.opponent_draws_on_leaving = true
              end
            end

            class CastExileTrigger < TriggeredAbility::CastThisSpell
              def call
                actor.opponent_draws_on_leaving = false
                choice = ExileChoice.new(actor: actor)
                game.add_choice(choice) if choice.choices.any?
              end
            end

            class LeavesDrawTrigger < TriggeredAbility::LeaveTheBattlefield
              class OpponentChoice < Magic::Choice::Targeted
                def choices = game.opponents(controller)

                def choice_amount = 1

                def resolve!(target:)
                  draw_card(player: target)
                end
              end

              def should_perform? = event.permanent == actor && actor.cast? && actor.card.opponent_draws_on_leaving

              def call
                actor.card.opponent_draws_on_leaving = false
                game.add_choice(OpponentChoice.new(actor: actor))
              end
            end

            def cast_triggers = [CastExileTrigger]
            def ltb_triggers = [LeavesDrawTrigger]
          RUBY
        end
      end
    end
  end
end
