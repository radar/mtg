# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Copy it. You may choose new targets for the copy." / "Copy that spell." in a "Whenever you cast ..." trigger: the
      # spell is the one just cast (`spell`, from TriggeredAbility::SpellCast). A permanent spell becomes a token copy
      # (rule 707.10a); anything else goes through CopyEffect, which asks for new targets.
      class CopyCastSpell < Data.define(:new_targets)
        include Effect

        LINE = /\ACopy (?:it|that spell)\.(?<new_targets> You may choose new targets for the copy\.)?\z/i

        def self.parse(text)
          new(new_targets: true) if LINE.match(text)
        end

        def resolve_call
          <<~RUBY.chomp
            if spell.permanent?
              Permanent.token_copy(game: game, owner: controller, card: spell)
            else
              Magic::CopyEffect.resolve_with_choice!(actor: #{Effect::THIS}, receiver: spell, targets: event.targets)
            end
          RUBY
        end
      end
    end
  end
end
