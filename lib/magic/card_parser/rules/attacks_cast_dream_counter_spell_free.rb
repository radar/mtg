# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Whenever ~ attacks, you may cast a spell from among cards you own in exile with dream counters on them without
      # paying its mana cost." (Goliath Daydreamer.) A `Choice::May` lists the controller's exiled cards with a dream
      # counter; resolving it casts the picked card by effect with a zero mana cost.
      class AttacksCastDreamCounterSpellFree < Data.define
        include Rule

        LINE = /\AWhenever ~ attacks, you may cast a spell from among cards you own in exile with dream counters on them without paying its mana cost\.?\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = %i[creature]
        def hook = :event_handlers
        def handled_event = "Events::CreatureAttacked"
        def class_base_name = "DreamAttacksTrigger"

        def class_source(name)
          <<~RUBY
            class DreamCastChoice < Magic::Choice::May
              def choices
                game.exile.select { |card| card.dream_counter && card.owner == controller }
              end

              def target_choices
                Magic::Targets::Choices.new(choices:, amount: 1)
              end

              def single_target?
                true
              end

              def resolve!(target:, targets: [])
                raise ArgumentError, "\#{target.name} isn't exiled with a dream counter" unless choices.include?(target)

                controller.cast(card: target, by_effect: true) do |action|
                  action.mana_cost = 0
                  action.targeting(*targets) if targets.any?
                end
              end
            end

            class #{name} < TriggeredAbility
              def should_perform?
                event.attacker == actor
              end

              def call
                choice = DreamCastChoice.new(actor: actor)
                game.choices.add(choice) if choice.choices.any?
              end
            end
          RUBY
        end
      end
    end
  end
end
