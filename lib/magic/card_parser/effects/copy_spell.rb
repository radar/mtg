# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Copy target instant or sorcery spell. You may choose new targets for the copy." The target is a spell on the
      # stack (never the copying spell itself); CopyEffect asks the controller for new targets.
      class CopySpell < Data.define(:controlled)
        include Effect

        LINE = /\ACopy target instant or sorcery spell(?<controlled> you control)?\. You may choose new targets for the copy\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(controlled: !m[:controlled].nil?)
        end

        def target_choices
          spells = "game.stack.spells.reject { _1.card == self }.select { _1.card.instant? || _1.card.sorcery? }"
          controlled ? "#{spells}.select { _1.card.controller == controller }" : spells
        end

        def resolve_call = "Magic::CopyEffect.resolve_with_choice!(actor: self, receiver: target.card, targets: target.targets)"
      end
    end
  end
end
