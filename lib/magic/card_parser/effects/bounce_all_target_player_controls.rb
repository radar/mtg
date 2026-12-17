# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Return all nonland permanents target player controls to their owner's hand." (River's Rebuke). The player is
      # the target; "permanents" / "creatures" / "nonland permanents" picks what is returned.
      class BounceAllTargetPlayerControls < Data.define(:who, :kind)
        include Effect

        KINDS = { "nonland permanents" => "nonland", "permanents" => "permanents", "creatures" => "creatures" }.freeze
        LINE = /\AReturn all (?<kind>#{KINDS.keys.join('|')}) target (?<who>player|opponent) controls to their (?:owners' hands|owner's hand)\.?\z/i

        def self.parse(text)
          new(who: $~[:who].downcase, kind: KINDS.fetch($~[:kind].downcase)) if LINE.match(text)
        end

        def target_choices = who == "player" ? "game.players" : "game.opponents(controller)"

        def resolve_call
          "Magic::Permanent.move_together(battlefield.controlled_by(target).#{kind}) { bounce _1 }"
        end
      end
    end
  end
end
