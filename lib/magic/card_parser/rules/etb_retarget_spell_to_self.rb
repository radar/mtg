# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "When ~ enters, you may change the target of target instant or sorcery spell with a single target to ~."
      # (Hydroelectric Specimen) -> an enter-the-battlefield trigger that offers an optional choice among instant and
      # sorcery spells on the stack with exactly one target that can legally target this permanent.
      class EtbRetargetSpellToSelf < Data.define
        include Rule

        LINE = /\AWhen ~ enters(?: the battlefield)?, you may change the target of target instant or sorcery spell with a single target to ~\.?\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = PERMANENT_KINDS
        def hook = :etb_triggers
        def class_base_name = "RetargetSpellTrigger"

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility::EnterTheBattlefield
              class RetargetChoice < Magic::Choice::Targeted
                def choices
                  game.stack.spells.select do |spell|
                    (spell.card.instant? || spell.card.sorcery?) && spell.targets.size == 1 && spell.can_target?(actor)
                  end
                end

                def choice_amount = 0..1

                def resolve!(target:)
                  target.targeting(actor)
                end
              end

              def call
                choice = RetargetChoice.new(actor: actor)
                game.add_choice(choice) if choice.choices.any?
              end
            end
          RUBY
        end
      end
    end
  end
end
