# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Return target creature card from your graveyard to your hand." / "Return
      # target card from your graveyard to your hand." / "Return up to one target Goblin
      # card from your graveyard to your hand." "Return target card of the chosen type from your graveyard to your
      # hand." (Dawn-Blessed Pennant) filters by the source's `chosen_creature_type`.
      class ReturnFromGraveyard < Data.define(:card_type, :optional, :chosen)
        include Effect

        LINE = /\AReturn (?<up_to>up to one )?target (?:(?<type>[\w-]+(?: or [\w-]+)?) )?card (?<chosen>of the chosen type )?from your graveyard to your hand\.?\z/i

        def initialize(card_type:, optional: false, chosen: false) = super

        def self.parse(text)
          return unless LINE.match(text)

          new(card_type: $~[:type]&.split(" or ")&.map(&:capitalize)&.join(" or "), optional: !$~[:up_to].nil?, chosen: !$~[:chosen].nil?)
        end

        def target_choices
          cards = "controller.graveyard.cards"
          return "#{cards}.select { source.chosen_creature_type && _1.type?(source.chosen_creature_type) }" if chosen
          return "#{cards}.to_a" unless card_type
          return "#{cards}.select(&:permanent?)" if card_type == "Permanent"

          checks = card_type.split(" or ").map { "_1.type?(#{_1.inspect})" }.join(" || ")
          "#{cards}.select { #{checks} }"
        end

        def optional_target? = optional

        def resolve_call = "target.move_to_hand!"
      end
    end
  end
end
