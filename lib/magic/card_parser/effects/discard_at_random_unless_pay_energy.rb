# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Then discard a card at random unless you pay {E}{E}." Paying is the choice (accept pays, decline discards);
      # with too little energy the discard happens at once.
      class DiscardAtRandomUnlessPayEnergy < Data.define(:amount)
        include Effect

        LINE = /\A(?:Then )?discard a card at random unless you pay (?<energy>(?:\{E\})+)\.?\z/i

        def self.parse(text)
          new(amount: $~[:energy].scan("{E}").size) if LINE.match(text)
        end

        def choice_base = "Magic::Choice::PayEnergyOrDiscardAtRandom"
        def choice_class_name = "PayEnergyOrDiscardChoice"
        def choice_args = "amount: #{amount}"
        def choice_guard = "#{choice_base}.new(actor: #{Effect::THIS}, #{choice_args}).can_pay?"

        def choice_prelude
          "#{choice_base}.discard_at_random(controller, except: #{Effect::THIS}) unless #{choice_guard}"
        end
      end
    end
  end
end
