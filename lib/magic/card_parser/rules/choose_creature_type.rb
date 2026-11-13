# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "As ~ enters, choose a creature type." The choice is stored on the permanent
      # (`chosen_creature_type`) for static abilities such as `CostReduction`'s "of the chosen type".
      # "As ~ enters, choose Elemental, Elf, Faerie, Giant, Goblin, Kithkin, Merfolk, or Treefolk." (Dawn-Blessed
      # Pennant) limits the answer to that list.
      #
      # "As ~ enters, choose a creature type. ~ enters with a fellowship counter on it for each creature you control of the
      # chosen type." (Banner of Kinship): the counters are put on once the type is chosen, by the choice itself. (They
      # arrive just after it enters, not as it enters; nothing in the engine can tell the difference for a noncreature.)
      class ChooseCreatureType < Data.define(:options, :counter)
        include Rule

        LINE = /\AAs ~ enters(?: the battlefield)?, choose (?:a creature type|(?<list>[A-Z][\w-]*(?:, (?:or )?[A-Z][\w-]*)+))\.(?: ~ enters with an? (?<counter>[a-z]+) counter on it for each creature you control of the chosen type\.)?\z/i

        def initialize(options:, counter: nil) = super

        def self.parse(line)
          line = "#{line}." unless line.end_with?(".")
          return unless (m = LINE.match(line))

          new(options: m[:list]&.split(/, (?:or )?/), counter: m[:counter])
        end

        def kinds = PERMANENT_KINDS
        def hook = :etb_triggers
        def class_base_name = "ChooseCreatureTypeTrigger"

        def class_source(name)
          return counter_class_source(name) if counter

          extra = ", options: #{options.inspect}" if options
          <<~RUBY
            class #{name} < TriggeredAbility::EnterTheBattlefield
              def call
                game.choices.add(Magic::Choice::ChooseCreatureTypeForPermanent.new(actor: actor#{extra}))
              end
            end
          RUBY
        end

        private

        def counter_class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility::EnterTheBattlefield
              class TypeAndCountersChoice < Magic::Choice::ChooseCreatureTypeForPermanent
                def resolve!(creature_type:)
                  super
                  amount = actor.controller.creatures.count { _1.type?(creature_type) }
                  actor.add_counter(#{counter.downcase.inspect}, amount:) if amount.positive?
                end
              end

              def call
                game.choices.add(TypeAndCountersChoice.new(actor: actor))
              end
            end
          RUBY
        end
      end
    end
  end
end
