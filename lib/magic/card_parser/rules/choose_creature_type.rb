# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "As ~ enters, choose a creature type." The choice is stored on the permanent
      # (`chosen_creature_type`) for static abilities such as `CostReduction`'s "of the chosen type".
      class ChooseCreatureType < Data.define
        include Rule

        LINE = /\AAs ~ enters(?: the battlefield)?, choose a creature type\.?\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = PERMANENT_KINDS
        def hook = :etb_triggers
        def class_base_name = "ChooseCreatureTypeTrigger"

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility::EnterTheBattlefield
              def call
                game.choices.add(Magic::Choice::ChooseCreatureTypeForPermanent.new(actor: actor))
              end
            end
          RUBY
        end
      end
    end
  end
end
