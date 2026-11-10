# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "This Vehicle becomes an artifact creature until end of turn." The Vehicle keeps its printed power and
      # toughness, so only the Creature type is added (`Permanent#add_types`).
      class VehicleBecomesCreature < Data.define
        include Effect

        LINE = /\A(?:This Vehicle|~) becomes an artifact creature until end of turn\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def resolve_call = "#{THIS}.add_types(T::Creature)\n#{THIS}.apply_continuous_effects!"
      end
    end
  end
end
