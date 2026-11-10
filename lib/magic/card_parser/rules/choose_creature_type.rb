# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "As ~ enters, choose a creature type." The choice is stored on the permanent
      # (`chosen_creature_type`) for static abilities such as `CostReduction`'s "of the chosen type".
      # "As ~ enters, choose Elemental, Elf, Faerie, Giant, Goblin, Kithkin, Merfolk, or Treefolk." (Dawn-Blessed
      # Pennant) limits the answer to that list.
      class ChooseCreatureType < Data.define(:options)
        include Rule

        LINE = /\AAs ~ enters(?: the battlefield)?, choose (?:a creature type|(?<list>[A-Z][\w-]*(?:, (?:or )?[A-Z][\w-]*)+))\.?\z/i

        def self.parse(line)
          return unless (m = LINE.match(line))

          new(options: m[:list]&.split(/, (?:or )?/))
        end

        def kinds = PERMANENT_KINDS
        def hook = :etb_triggers
        def class_base_name = "ChooseCreatureTypeTrigger"

        def class_source(name)
          extra = ", options: #{options.inspect}" if options
          <<~RUBY
            class #{name} < TriggeredAbility::EnterTheBattlefield
              def call
                game.choices.add(Magic::Choice::ChooseCreatureTypeForPermanent.new(actor: actor#{extra}))
              end
            end
          RUBY
        end
      end
    end
  end
end
