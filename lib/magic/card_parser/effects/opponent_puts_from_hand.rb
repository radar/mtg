# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Target opponent may put a creature card from their hand onto the battlefield." (Wumpus Aberration). The
      # opponent decides (`Choice::PutFromHandOntoBattlefield`); nothing is asked when their hand has no such card.
      class OpponentPutsFromHand < Data.define(:type)
        include Effect

        LINE = /\ATarget opponent may put an? (?<type>creature|land|artifact|enchantment) card from their hand onto the battlefield\.?\z/i

        def self.parse(text)
          new(type: $~[:type].downcase.to_sym) if LINE.match(text)
        end

        def target_choices = "game.opponents(controller)"

        def resolve_call
          <<~RUBY.chomp
            choice = Magic::Choice::PutFromHandOntoBattlefield.new(actor: #{Effect::THIS}, player: target, type: #{type.inspect})
            game.add_choice(choice) if choice.choices.any?
          RUBY
        end
      end
    end
  end
end
