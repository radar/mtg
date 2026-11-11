# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Target creature you control fights target creature an opponent controls." (Brigid's Command, a mode). Two
      # targets chosen on casting (`multi_target?`, `resolve!(targets:)`); the fight is skipped if either is gone.
      class FightTargets < Data.define
        include Effect

        LINE = /\ATarget creature you control fights target creature (?:an opponent controls|you don't control)\.?\z/i

        def self.parse(text)
          new if LINE.match(text)
        end

        def multi_target? = true
        def distinct_targets? = true
        def target_choices = "[battlefield.controlled_by(controller).creatures, battlefield.not_controlled_by(controller).creatures]"

        def resolve_call
          "mine, other = targets\nmine.fights!(other) if mine && other"
        end
      end
    end
  end
end
