# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Choose exactly two creatures you control. You draw X cards and the chosen creatures get +X/+X and gain
      # trample until end of turn, where X is the difference between the chosen creatures' powers." (Spry and Mighty.)
      # The creatures are picked as the spell resolves, by a Choice::ChooseTwoCreaturesPowerDifference, which is only
      # asked when you control at least two.
      class ChooseTwoCreaturesPowerDifference < Data.define
        include Effect

        LINE = /\AChoose exactly two creatures you control\. You draw X cards and the chosen creatures get \+X\/\+X and gain trample until end of turn, where X is the difference between the chosen creatures' powers\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def resolve_call
          <<~RUBY
            choice = Magic::Choice::ChooseTwoCreaturesPowerDifference.new(actor: #{THIS})
            game.add_choice(choice) if choice.choices.count >= 2
          RUBY
        end
      end
    end
  end
end
