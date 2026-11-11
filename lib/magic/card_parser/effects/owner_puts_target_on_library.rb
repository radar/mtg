# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "The owner of target spell or creature puts it on their choice of the top or bottom of their library." (Swat
      # Away). The target is any spell on the stack (other than this one) or any creature; the owner gets a
      # `Choice::OwnerTopOrBottom`.
      class OwnerPutsTargetOnLibrary < Data.define
        include Effect

        LINE = /\AThe owner of target spell or creature puts it on their choice of the top or bottom of their library\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def target_choices = "[*game.stack.spells.reject { |spell| spell.card == self }, *battlefield.creatures]"
        def resolve_call = "game.choices.add(Choice::OwnerTopOrBottom.new(actor: self, target:))"
      end
    end
  end
end
