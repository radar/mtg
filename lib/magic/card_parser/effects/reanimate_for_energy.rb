# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Choose up to one target artifact or creature card in your graveyard. You get {E}{E}. Then you may pay an amount
      # of {E} equal to that card's mana value. If you do, return it from your graveyard to the battlefield."
      # (Jolted Awake) The whole text is one effect: the energy is gained even when no card was chosen, and the
      # payment is a Choice::PayEnergy sized by the chosen card.
      class ReanimateForEnergy < Data.define(:gained)
        include Effect

        LINE = /\AChoose up to one target artifact or creature card in your graveyard\. You get (?<energy>(?:\{E\})+)\. Then you may pay an amount of \{E\} equal to that card's mana value\. If you do, return it from your graveyard to the battlefield\.?\z/i

        def self.parse(text)
          new(gained: $~[:energy].scan("{E}").size) if LINE.match(text)
        end

        def optional_target? = true
        def targets_as_list? = true
        def multi_target? = true
        def distinct_targets? = true
        def target_choices = "[controller.graveyard.cards.select { _1.artifact? || _1.creature? }]"
        def definitions
          <<~RUBY
            class EnergyReanimateChoice < Magic::Choice::PayEnergy
              attr_reader :card

              def initialize(actor:, card:)
                @card = card
                super(actor:, amount: card.mana_value)
              end

              def resolve!
                super
                reanimate(card, controller: chooser) if card.zone&.graveyard?
              end
            end
          RUBY
        end

        def resolve_call
          <<~RUBY.chomp
            gain_energy #{gained}
            card = targets.first
            if card&.zone&.graveyard?
              choice = EnergyReanimateChoice.new(actor: #{Effect::THIS}, card:)
              game.add_choice(choice) if choice.can_pay?
            end
          RUBY
        end
      end
    end
  end
end
