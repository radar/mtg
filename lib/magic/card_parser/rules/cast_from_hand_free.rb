# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "You may cast spells from your hand without paying their mana costs." (Omniscience) -> a static ability answering
      # `may_pay_nothing_for?(card, player)` for the controller's cards in hand; cast with `pay_nothing: true`
      # (`Actions::Cast#pays_nothing_instead?`, the same optional alternative cost as Warped Space's).
      class CastFromHandFree < Data.define
        include Rule

        LINE = /\AYou may cast spells from your hand without paying their mana costs\.?\z/

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "CastFromHandFree"

        def class_source(name)
          "class #{name} < StaticAbility\n  def may_pay_nothing_for?(card, player) = player == controller && !!card.zone&.hand?\nend\n"
        end
      end
    end
  end
end
