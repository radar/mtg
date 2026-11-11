# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Target opponent gains control of target permanent you control." (Harmless Offering). Two targets chosen on
      # casting (`multi_target?`, `resolve!(targets:)`): the player, then the permanent (any `PermanentTarget` phrase).
      # Control changes for good; nothing happens if either target is gone.
      class GiveControl < Data.define(:who, :permanents)
        include Effect

        LINE = /\ATarget (?<who>opponent|player) gains control of #{PermanentTarget::PATTERN}\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))
          return if PermanentTarget.optional?(m)

          new(who: m[:who].downcase, permanents: PermanentTarget.choices(m))
        end

        def multi_target? = true
        def distinct_targets? = false

        def target_choices
          "[#{who == 'player' ? 'game.players' : 'game.opponents(controller)'}, #{permanents}]"
        end

        def resolve_call
          "player, permanent = targets\npermanent.controller = player if player && permanent"
        end
      end
    end
  end
end
