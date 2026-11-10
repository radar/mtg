# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Return target spell or nonland permanent an opponent controls to its owner's hand." The target is either an
      # opponent's spell on the stack (removed from it, back to its owner's hand) or one of their nonland permanents.
      class BounceSpellOrPermanent < Data.define
        include Effect

        LINE = /\AReturn target spell or nonland permanent an opponent controls to its owner's hand\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def target_choices
          "[*game.stack.spells.reject { |spell| spell.card == self || spell.player == controller }, " \
            "*battlefield.not_controlled_by(controller).reject(&:land?)]"
        end

        def resolve_call
          <<~RUBY.chomp
            if target.is_a?(Magic::Permanent)
              bounce(target)
            else
              game.stack.remove(target)
              target.card.move_to_hand!(target.card.owner)
            end
          RUBY
        end
      end
    end
  end
end
