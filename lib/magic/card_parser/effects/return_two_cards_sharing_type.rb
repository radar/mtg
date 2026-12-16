# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Return two target creature cards that share a creature type from your graveyard to your hand." (Unbury, a
      # mode). Two targets chosen on casting (`multi_target?`), different cards (`distinct_targets?`);
      # `targets_legal?` needs a creature type both have (the mode fizzles if that stops being true).
      class ReturnTwoCardsSharingType < Data.define
        include Effect

        LINE = /\AReturn two target creature cards that share a creature type from your graveyard to your hand\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def multi_target? = true
        def distinct_targets? = true
        def target_choices = "[controller.graveyard.creatures, controller.graveyard.creatures]"

        def definitions
          <<~RUBY
            def targets_legal?(targets)
              targets.size == 2 && Magic::Types::Creatures.values.any? { |type| targets.all? { _1.type?(type) } }
            end
          RUBY
        end

        def resolve_call = "targets.compact.each(&:move_to_hand!)"
      end
    end
  end
end
