# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Shuffle up to three target cards from your graveyard into your library." (Tamiyo Meets the Story Circle):
      # several targets, `resolve!(targets:)`; the chosen cards go into the library, which is then shuffled.
      class ShuffleTargetCardsFromGraveyard < Data.define(:max_targets)
        include Effect

        LINE = /\AShuffle up to (?<count>\w+) target cards from your graveyard into your library\.?\z/i

        def self.parse(text)
          new(max_targets: Number.parse($~[:count])) if LINE.match(text)
        end

        def target_choices = "controller.graveyard.cards"
        def optional_target? = true
        def definitions = (max_targets.is_a?(Integer) ? nil : "def max_targets = #{max_targets}\n")
        def resolve_call = "targets.each { _1.move_zone!(to: controller.library) }\ncontroller.shuffle!"
      end
    end
  end
end
