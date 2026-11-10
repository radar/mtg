# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Players can't untap more than one nonbasic land during their untap steps." (Winter Moon): the first tapped
      # nonbasic land may untap, the rest stay tapped (`cannot_untap_during_untap_step` hook).
      class LimitUntapping < Data.define
        include Rule

        LINE = /\APlayers can't untap more than one nonbasic land during their untap steps\.?\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "LimitNonbasicLandUntapping"

        def class_source(name)
          <<~RUBY
            class #{name} < StaticAbility
              def cannot_untap_during_untap_step(permanents, _active_player)
                permanents.select { _1.land? && !_1.basic_land? && _1.tapped? }.drop(1)
              end
            end
          RUBY
        end
      end
    end
  end
end
