# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Spells you control can't be countered." A permanent's static ability: `Card#can_be_countered?` asks every
      # battlefield static ability answering `prevents_countering?(card)` (Hexing Squelcher).
      class SpellsCantBeCountered < Data.define
        include Rule

        LINE = /\ASpells you control can't be countered\.?\z/

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "PreventCountering"

        def class_source(name)
          "class #{name} < StaticAbility\n  def prevents_countering?(card) = card.controller == controller\nend\n"
        end
      end
    end
  end
end
