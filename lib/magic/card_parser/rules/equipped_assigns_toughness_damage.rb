# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "As long as equipped creature's toughness is greater than its power, it assigns combat damage equal to its
      # toughness rather than its power." (Bark of Doran) -> the `assigns_toughness_damage?` hook that
      # `Permanent#assigns_toughness_damage?` asks each attachment.
      class EquippedAssignsToughnessDamage < Data.define
        include Rule

        LINE = /\AAs long as equipped creature's toughness is greater than its power, it assigns combat damage equal to its toughness rather than its power\.?\z/

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = [:equipment]

        def body_source = "def assigns_toughness_damage?(creature) = creature.toughness > creature.power"
      end
    end
  end
end
