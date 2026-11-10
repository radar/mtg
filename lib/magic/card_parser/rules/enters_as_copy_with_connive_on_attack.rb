# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "You may have ~ enter as a copy of any creature on the battlefield, except it has "Whenever ~ attacks, it
      # connives."" (Copycrook) `enters_as_copy` holds off state-based actions until the enters trigger settles the
      # optional copy choice. The copy keeps the connive trigger through `copy_exception_handlers`.
      class EntersAsCopyWithConniveOnAttack < Data.define
        include Rule

        LINE = /\AYou may have (?:~|this creature) enter as a copy of any creature on the battlefield, except it has "Whenever (?:~|this creature) attacks, it connives\."\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = %i[creature]
        def hook = :etb_triggers
        def class_base_name = "EntersAsCopyTrigger"

        def body_source
          <<~RUBY
            enters_as_copy
            connive :attacks

            def copy_exception_handlers = { Events::FinalAttackersDeclared => TriggeredAbility::ConniveOnAttack }

            class CopyChoice < Magic::Choice::Targeted
              def choices = game.battlefield.creatures.except(actor)

              def choice_amount = 1

              def resolve!(target:)
                actor.copied_card = target.copiable_card
                actor.copy_choice_pending = false
              end
            end

            class MayCopyChoice < Magic::Choice::May
              def resolve!
                game.choices.add(CopyChoice.new(actor: actor))
              end

              def decline!
                actor.copy_choice_pending = false
              end
            end
          RUBY
        end

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility::EnterTheBattlefield
              def call
                if CopyChoice.new(actor: actor).choices.any?
                  game.choices.add(MayCopyChoice.new(actor: actor))
                else
                  actor.copy_choice_pending = false
                end
              end
            end
          RUBY
        end
      end
    end
  end
end
