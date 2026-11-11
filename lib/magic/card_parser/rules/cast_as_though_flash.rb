# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "You may cast spells as though they had flash." (High Fae Trickster) / "You may cast creature spells as though
      # they had flash." / "noncreature spells" -> an `Abilities::Static::GrantFlash` for the controller's spells.
      class CastAsThoughFlash < Data.define(:type)
        include Rule

        LINE = /\AYou may cast (?:(?<type>(?:non)?[a-z]+) )?spells as though they had flash\.?\z/

        def self.parse(line)
          return unless (m = LINE.match(line))

          new(type: m[:type])
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "Flash"

        def class_source(name)
          "class #{name} < Abilities::Static::GrantFlash\n  def grants_flash?(card, player) = player == controller#{type_check}\nend\n"
        end

        private

        def type_check
          return "" unless type

          name = type.delete_prefix("non").capitalize
          " && #{type.start_with?('non') ? '!' : ''}card.type?(#{name.inspect})"
        end
      end
    end
  end
end
