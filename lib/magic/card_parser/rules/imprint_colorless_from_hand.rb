# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "When ~ enters, you may exile a colorless card with mana value 7 or greater from your hand." (Ugin's Labyrinth)
      # Exiles the chosen card "with" the permanent (`Permanent#exile_with_this!`); no choice is offered when the hand
      # holds no matching card.
      class ImprintColorlessFromHand < Data.define(:minimum)
        include Rule

        LINE = /\AWhen ~ enters(?: the battlefield)?, you may exile a colorless card with mana value (?<minimum>\d+) or greater from your hand\.?\z/i

        def self.parse(line)
          m = LINE.match(line)
          new(minimum: m[:minimum].to_i) if m
        end

        def kinds = PERMANENT_KINDS
        def hook = :etb_triggers
        def class_base_name = "ImprintTrigger"

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility::EnterTheBattlefield
              class ImprintChoice < Magic::Choice
                def prompt = "Exile a colorless card with mana value #{minimum} or greater from your hand."

                def choices = hand.select { _1.colorless? && _1.mana_value >= #{minimum} }

                def resolve!(target:)
                  actor.exile_with_this!(target)
                end

                def decline! = nil
              end

              def call
                choice = ImprintChoice.new(actor: actor)
                game.add_choice(choice) if choice.choices.any?
              end
            end
          RUBY
        end
      end
    end
  end
end
