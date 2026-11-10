# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Tap all creatures target player controls. You may pay any amount of {E}. If you do, choose up to that many
      # creatures tapped this way. Put a stun counter on each of them." (Suppression Ray). The whole text is one effect:
      # the creatures that actually became tapped are remembered by `PayChoice` (`Choice::PayAnyEnergy`), which hands
      # them to `StunChoice` once the energy amount is known. Answer that with `game.resolve_choice!(creatures: [...])`;
      # declining chooses none.
      class TapPlayerCreaturesStunPerEnergy < Data.define
        include Effect

        LINE = /\ATap all creatures target player controls\. You may pay any amount of \{E\}\. If you do, choose up to that many creatures tapped this way\. Put a stun counter on each of them\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def target_choices = "game.players"

        def definitions
          <<~RUBY
            class StunChoice < Magic::Choice::May
              def initialize(actor:, creatures:, amount:)
                @creatures = creatures
                @amount = amount
                super(actor: actor)
              end

              def choices = @creatures

              def prompt = "Choose up to \#{@amount} creatures to put a stun counter on."

              def resolve!(creatures: [])
                chosen = Array(creatures)
                raise ArgumentError, "choose at most \#{@amount} creatures" if chosen.size > @amount || chosen.uniq.size != chosen.size
                raise ArgumentError, "choose only creatures tapped this way" unless (chosen - choices).empty?

                chosen.each { add_counter("stun", to: _1) }
              end
            end

            class PayChoice < Magic::Choice::PayAnyEnergy
              def initialize(actor:, creatures:)
                @creatures = creatures
                super(actor: actor)
              end

              def paid(amount)
                return unless amount.positive? && @creatures.any?

                game.add_choice(StunChoice.new(actor: actor, creatures: @creatures, amount:))
              end
            end
          RUBY
        end

        def resolve_call
          <<~RUBY.chomp
            (tapped = target.creatures.reject(&:tapped?)
             tapped.each { tap_permanent(_1) }
             game.add_choice(PayChoice.new(actor: #{THIS}, creatures: tapped)) if controller.energy.positive?)
          RUBY
        end
      end
    end
  end
end
