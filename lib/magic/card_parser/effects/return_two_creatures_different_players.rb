# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Choose two target creatures controlled by different players. Return those creatures to their owners'
      # hands." (Run Away Together). Two sentences, one effect (`SPAN` keeps them together in EffectList). Two
      # targets chosen on casting (`multi_target?`), and `targets_legal?` rejects two creatures with the same
      # controller (the spell fizzles if that stops being true on resolution).
      class ReturnTwoCreaturesDifferentPlayers < Data.define
        include Effect

        SPAN = /Choose two target creatures controlled by different players\. Return those creatures to their owners' hands\./i
        LINE = /\A#{SPAN}\z/

        def self.parse(text)
          new if LINE.match?(text)
        end

        def multi_target? = true
        def distinct_targets? = true
        def target_choices = "[battlefield.creatures, battlefield.creatures]"

        def definitions
          <<~RUBY
            def targets_legal?(targets)
              targets.map(&:controller).uniq.size == targets.size
            end
          RUBY
        end

        def resolve_call = "Magic::Permanent.move_together(targets.compact, &:return_to_hand)"
      end
    end
  end
end
