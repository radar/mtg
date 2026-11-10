# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Whenever ~ attacks, exile up to one other target nonland permanent. At the beginning of the next end step,
      # return that card to the battlefield under its owner's control. If it entered under your control, put a +1/+1
      # counter on ~." (Phelia, Exuberant Shepherd). An `AttackDeclared` trigger that queues a targeted
      # `Choice` (0..1 other nonland permanents); the exiled card comes back through a `DelayedReturn`, which rewards
      # the source when the card returns under its controller's control.
      class AttackExileOtherReturnAtEndStep < Data.define
        include Rule

        LINE = /\AWhenever ~ attacks, exile up to one other target nonland permanent\. At the beginning of the next end step, return that card to the battlefield under its owner's control\. If it entered under your control, put a \+1\/\+1 counter on ~\.?\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = %i[creature]
        def hook = :event_handlers
        def class_base_name = "ExileOtherUntilEndStepTrigger"
        def handled_event = "Events::AttackDeclared"

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility
              class ExileChoice < Magic::Choice::Targeted
                def prompt = "Choose up to one other nonland permanent to exile."
                def choices = battlefield.permanents.nonland.reject { _1.equal?(actor) }
                def choice_amount = 0..1

                def resolve!(target:)
                  card = target.card
                  exile_target(target)
                  game.subscribe(DelayedReturn.new(game: game, cards: [card], reward_for: controller, reward_to: actor))
                end

                def decline! = nil
              end

              def should_perform? = event.attack.attacker == actor

              def call
                choice = ExileChoice.new(actor: actor)
                game.add_choice(choice) if choice.choices.any?
              end
            end
          RUBY
        end
      end
    end
  end
end
