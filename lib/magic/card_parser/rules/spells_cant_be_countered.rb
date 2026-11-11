# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Spells you control can't be countered." A permanent's static ability: `Card#can_be_countered?` asks every
      # battlefield static ability answering `prevents_countering?(card)` (Hexing Squelcher).
      #
      # "Instant and sorcery spells you control can't be countered." (Sphinx of the Final Word) limits it to those types.
      class SpellsCantBeCountered < Data.define(:types)
        include Rule

        LINE = /\A(?:(?<types>[A-Z][a-z]+(?: and [a-z]+)?) spells|Spells) you control can't be countered\.?\z/

        def initialize(types: []) = super

        def self.parse(line)
          return unless (m = LINE.match(line))

          new(types: m[:types].to_s.split(" and ").map(&:capitalize))
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "PreventCountering"

        def class_source(name)
          check = types.empty? ? "" : " && (#{types.map { "card.type?(#{_1.inspect})" }.join(' || ')})"
          "class #{name} < StaticAbility\n  def prevents_countering?(card) = card.controller == controller#{check}\nend\n"
        end
      end
    end
  end
end
