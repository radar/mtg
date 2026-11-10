# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Create a 2/1 white Cat Warrior creature token, then put a vigilance counter on a creature you control." (Ajani
      # Fells the Godsire). Nothing is targeted: the controller picks the creature as the effect resolves (a
      # `CounterChoice`, which may pick the new token), and it is skipped when they control no creature.
      class TokenThenCounterOnCreature < Data.define(:token, :counter)
        include Effect

        LINE = /\A(?<create>Create [^.]+?), then put an? (?<counter>[a-z]+) counter on a creature you control\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          token = CreateToken.parse("#{m[:create]}.") or return
          Magic::Counters[m[:counter].downcase] # raises for an unknown counter type
          new(token:, counter: m[:counter].downcase)
        rescue RuntimeError, ArgumentError => e
          raise unless e.message.start_with?("Unknown counter type")
        end

        def definitions
          [token.definitions, <<~RUBY].join("\n")
            class CounterChoice < Magic::Choice::Targeted
              def choices
                battlefield.creatures.controlled_by(controller)
              end

              def choice_amount = 1

              def resolve!(target:)
                add_counter #{counter.inspect}, to: target, amount: 1
              end
            end
          RUBY
        end

        def resolve_call
          "#{token.resolve_call}\nchoice = CounterChoice.new(actor: #{THIS})\ngame.add_choice(choice) if choice.choices.any?"
        end
      end
    end
  end
end
