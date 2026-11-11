# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "You can spend mana of any type to cast creature spells." (Vizier of the Menagerie) / "... to cast spells." -> a
      # static ability answering `any_mana_type_for?(card, player)`, which `Actions::Cast#any_color_for_any_cost?` reads.
      class SpendAnyManaType < Data.define(:type)
        include Rule

        LINE = /\AYou can spend mana of any type to cast (?:(?<type>[a-z]+) )?spells\.?\z/

        def self.parse(line)
          return unless (m = LINE.match(line))

          new(type: m[:type])
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "SpendAnyManaType"

        def class_source(name)
          check = type ? " && card.type?(#{type.capitalize.inspect})" : ""
          "class #{name} < StaticAbility\n  def any_mana_type_for?(card, player) = player == controller#{check}\nend\n"
        end
      end
    end
  end
end
