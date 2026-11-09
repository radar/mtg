# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Fabricate N": when this enters, put N +1/+1 counters on it or create N 1/1 colorless Servo artifact
      # creature tokens.
      class Fabricate < Data.define(:amount)
        include Rule

        def self.parse(line)
          new(amount: Number.parse($~[:amount])) if (m = /\AFabricate (?<amount>\d+|\w+)\z/i.match(line))
        end

        def kinds = %i[creature]
        def hook = :etb_triggers
        def class_base_name = "FabricateTrigger"

        def body_source
          <<~RUBY
            FabricateServoToken = Token.create("Servo") do
              type T::Artifact, T::Creature, T::Creatures["Servo"]
              power 1
              toughness 1
            end

            class FabricateChoice < Magic::Choice
              COUNTERS = :counters
              TOKENS = :tokens

              def modes
                {
                  COUNTERS => "Put #{amount} +1/+1 counter(s) on it",
                  TOKENS => "Create #{amount} 1/1 colorless Servo artifact creature token(s)"
                }
              end

              def prompt = "Fabricate #{amount}: choose one."

              def resolve!(mode:)
                case mode
                when COUNTERS
                  add_counter("+1/+1", to: actor, amount: #{amount})
                when TOKENS
                  #{amount}.times { create_token(token: FabricateServoToken) }
                end
              end
            end
          RUBY
        end

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility::EnterTheBattlefield
              def call
                game.choices.add(FabricateChoice.new(actor: actor))
              end
            end
          RUBY
        end
      end
    end
  end
end
