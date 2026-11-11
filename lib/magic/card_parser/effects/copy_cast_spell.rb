# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Copy it. You may choose new targets for the copy." / "Copy that spell." in a "Whenever you cast ..." trigger: the
      # spell is the one just cast (`spell`, from TriggeredAbility::SpellCast). A permanent spell becomes a token copy
      # (rule 707.10a); anything else goes through CopyEffect, which asks for new targets.
      #
      # "Copy it for each other instant and sorcery spell you've cast before it this turn. You may choose new targets for
      # the copies." (Thousand-Year Storm): that many copies, counted from the turn's `SpellCast` log up to this cast.
      class CopyCastSpell < Data.define(:new_targets, :per_earlier)
        include Effect

        LINE = /\ACopy (?:it|that spell)\.(?<new_targets> You may choose new targets for the copy\.)?\z/i
        PER_EARLIER = /\ACopy it for each other instant and sorcery spell you've cast before it this turn\. You may choose new targets for the copies\.?\z/i

        def self.parse(text)
          return new(new_targets: true, per_earlier: true) if PER_EARLIER.match?(text)

          new(new_targets: true, per_earlier: false) if LINE.match(text)
        end

        def resolve_call
          return per_earlier_call if per_earlier

          <<~RUBY.chomp
            if spell.permanent?
              Permanent.token_copy(game: game, owner: controller, card: spell)
            else
              Magic::CopyEffect.resolve_with_choice!(actor: #{Effect::THIS}, receiver: spell, targets: event.targets)
            end
          RUBY
        end

        private

        def per_earlier_call
          <<~RUBY.chomp
            copies = game.current_turn.spells_cast.take_while { !_1.equal?(event) }
                         .count { _1.player == controller && (_1.type?("Instant") || _1.type?("Sorcery")) }
            Magic::CopyEffect.resolve_with_choice!(actor: #{Effect::THIS}, receiver: spell, targets: event.targets, copies: copies) if copies.positive?
          RUBY
        end
      end
    end
  end
end
