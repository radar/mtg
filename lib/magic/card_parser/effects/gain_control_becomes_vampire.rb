# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Gain control of target creature. It becomes a Vampire in addition to its other types. Put a lifelink counter on
      # it if you control a white permanent other than that creature or ~." (Sorin of House Markov's -6). The three
      # sentences are one effect (`SPAN` keeps them together in EffectList). Control and the Vampire type last
      # indefinitely; the lifelink counter needs another white permanent besides the creature and the source.
      class GainControlBecomesVampire < Data.define
        include Effect

        SPAN = /Gain control of target creature\. It becomes a Vampire in addition to its other types\. Put a lifelink counter on it if you control a white permanent other than that creature or ~\./i
        LINE = /\A#{SPAN}\z/

        def self.parse(text)
          new if LINE.match?(text)
        end

        def target_choices = "game.battlefield.creatures"

        def resolve_call
          <<~RUBY.chomp
            target.controller = controller
            target.add_types(T::Creatures["Vampire"], until_eot: false)
            if controller.permanents.any? { _1 != target && _1 != #{THIS} && _1.colors.include?(:white) }
              add_counter Counters::Lifelink, to: target
            end
          RUBY
        end
      end
    end
  end
end
