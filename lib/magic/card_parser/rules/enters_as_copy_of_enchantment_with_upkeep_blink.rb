# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "You may have ~ enter as a copy of an enchantment you control, except it has "At the beginning of your upkeep,
      # you may exile ~. If you do, return it to the battlefield under its owner's control."" (Estrid's Invocation)
      # Same optional copy choice as a creature copier (see EntersAsCopyWithConniveOnAttack), but the choices are the
      # controller's other enchantments and the copy keeps the upkeep blink through `copy_exception_handlers`.
      class EntersAsCopyOfEnchantmentWithUpkeepBlink < Data.define
        include Rule

        LINE = /\AYou may have (?:~|this enchantment) enter as a copy of an enchantment you control, except it has "At the beginning of your upkeep, you may exile (?:~|this enchantment)\. If you do, return it to the battlefield under its owner's control\."\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = %i[enchantment]
        def hook = :etb_triggers
        def class_base_name = "EntersAsCopyTrigger"

        def body_source
          <<~RUBY
            enters_as_copy

            def copy_exception_handlers = { Events::BeginningOfUpkeep => UpkeepBlinkTrigger }

            class CopyChoice < Magic::Choice::Targeted
              def choices = actor.controller.enchantments.reject { _1 == actor }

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

            class BlinkChoice < Magic::Choice::May
              def resolve!
                card = actor.card
                owner = actor.owner
                actor.exile!
                Permanent.put_onto_battlefield(game: game, card: card, owner: owner)
              end
            end

            class UpkeepBlinkTrigger < TriggeredAbility::BeginningOfYourUpkeep
              def call
                game.choices.add(BlinkChoice.new(actor: actor))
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
