# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Whenever you cast an instant or sorcery spell during your turn, flip a coin. If you lose the flip, ~ deals 1
      # damage to you. If you win the flip, you may exile ~. If you do, return him to the battlefield transformed under
      # his owner's control." (Ral, Monsoon Mage). A `TriggeredAbility::SpellCast` that flips with `Player#flip_coin!`
      # (specs stub it): a loss damages the controller, a win queues a `Choice::May` that calls
      # `Permanent#exile_and_return_transformed!`.
      class FlipOnCastMayTransform < Data.define(:types, :damage)
        include Rule

        LINE = /\AWhenever you cast an? (?<types>\w+(?: or \w+)?) spell during your turn, flip a coin\. If you lose the flip, ~ deals (?<damage>\d+) damage to you\. If you win the flip, you may exile ~\. If you do, return (?:him|her|it|them) to the battlefield transformed under (?:his|her|its|their) owner's control\.?\z/i

        def self.parse(line)
          return unless (m = LINE.match(line))

          new(types: m[:types].downcase.split(" or "), damage: m[:damage].to_i)
        end

        def kinds = PERMANENT_KINDS
        def hook = :event_handlers
        def class_base_name = "FlipTransformTrigger"
        def handled_event = "Events::SpellCast"

        def class_source(name)
          checks = types.map { "spell.type?(#{_1.capitalize.inspect})" }.join(" || ")
          <<~RUBY
            class #{name} < TriggeredAbility::SpellCast
              class FlipChoice < Magic::Choice::May
                def prompt = "Exile it, then return it transformed?"

                def resolve!
                  actor.exile_and_return_transformed! if actor.zone&.battlefield?
                end
              end

              def should_perform?
                event.player == controller && game.current_turn.active_player == controller && (#{checks})
              end

              def call
                if controller.flip_coin!
                  game.choices.add(FlipChoice.new(actor:)) if actor.zone&.battlefield?
                else
                  deal_damage(#{damage}, to: controller)
                end
              end
            end
          RUBY
        end
      end
    end
  end
end
