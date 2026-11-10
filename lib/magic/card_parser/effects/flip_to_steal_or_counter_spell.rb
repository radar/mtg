# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Choose target spell, then flip a coin. If you win the flip, gain control of that spell and you may choose new
      # targets for it. If you lose the flip, counter that spell." (Invert Polarity). The target is a spell on the stack
      # other than this one. Winning gives the caster control and, when the spell has targets, a may-retarget choice
      # (the same one Deflecting Swat uses); losing counters it.
      class FlipToStealOrCounterSpell < Data.define
        include Effect

        LINE = /\AChoose target spell, then flip a coin\. If you win the flip, gain control of that spell and you may choose new targets for it\. If you lose the flip, counter that spell\.?\z/i

        def self.parse(text)
          new if LINE.match(text)
        end

        def target_choices = "game.stack.spells.reject { _1.card == self }"

        def resolve_call
          <<~RUBY.chomp
            if controller.flip_coin!
              target.gain_control!(controller)
              if target.card.respond_to?(:target_choices) && target.targets.any?
                retarget = DeflectingSwat::RetargetChoice.new(actor: self, target_item: target)
                game.choices.add(DeflectingSwat::MayRetargetChoice.new(actor: self, target_item: target)) if retarget.choices.any?
              end
            else
              counter_spell(target)
            end
          RUBY
        end
      end
    end
  end
end
