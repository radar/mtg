# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "If a triggered ability of a colorless spell you control or another colorless permanent you control triggers, that
      # ability triggers an additional time." (Echoes of Eternity): a TriggeredAbilityDoubler. Permanents are consulted by
      # `Permanent#perform_trigger!`, a spell's own `cast_triggers` by `Actions::Cast`.
      class ExtraTriggerForColorless < Data.define(:placeholder)
        include Rule

        LINE = /\AIf a triggered ability of a colorless spell you control or another colorless permanent you control triggers, that ability triggers an additional time\.?\z/i

        def self.parse(line)
          new(placeholder: nil) if LINE.match(line)
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "TriggersAdditionalTime"

        def class_source(name)
          <<~RUBY
            class #{name} < Abilities::Static::TriggeredAbilityDoubler
              def doubles_trigger_for?(permanent, _event) = permanent != source && permanent.controller == controller && permanent.colorless?

              def doubles_spell_trigger_for?(spell, _event) = spell.controller == controller && spell.colorless?
            end
          RUBY
        end
      end
    end
  end
end
