# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "You may cast creature spells from the top of your library." (Eladamri, Korvecdal): a static ability
      # answering `permits_casting_from_top?` for the controller's top card, optionally limited to one card type.
      class CastFromTop < Data.define(:type)
        include Rule

        LINE = /\AYou may cast (?:(?<type>creature|artifact|enchantment|instant|sorcery|planeswalker) )?spells from the top of your library\.?\z/i

        def self.parse(line)
          return unless (m = LINE.match(line))

          new(type: m[:type]&.downcase)
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "CastFromTop#{type&.capitalize}"

        def class_source(name)
          <<~RUBY
            class #{name} < StaticAbility
              def permits_casting_from_top?(card)
                card.owner == controller && card == controller.library.first#{type ? " && card.#{type}?" : ''}
              end
            end
          RUBY
        end
      end
    end
  end
end
