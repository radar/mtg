# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Return one or two target nonland permanents to their owners' hands. Then if you control a Merfolk, create a
      # 1/1 white and blue Merfolk creature token for each permanent returned to its owner's hand this way."
      # (Wanderwine Farewell). Targets are chosen on casting like any "up to N target" spell (`max_targets`); the token
      # comes from `CreateToken`, which this effect delegates its definition to. The type check happens after the
      # bounce, so a Merfolk bounced by this spell no longer counts.
      class BounceOneOrTwoThenTokensIfType < Data.define(:type, :token)
        include Effect

        LINE = /\AReturn one or two target nonland permanents to their owners' hands\. Then if you control an? (?<type>[A-Z]\w+), create (?<token>an? \d+\/\d+ [^.]+? creature token) for each permanent returned to its owner's hand this way\.?\z/

        def self.parse(text)
          return unless (m = LINE.match(text))

          token = CreateToken.parse("Create #{m[:token]}.") or return
          new(type: m[:type], token: token)
        end

        def max_targets = 2
        def target_choices = "battlefield.nonland"
        def optional_target? = true
        def definitions = token.definitions

        def resolve_call
          <<~RUBY.chomp
            returned = targets.first(2)
            Magic::Permanent.move_together(returned) { bounce _1 }
            game.tick!
            create_token(token: #{token.token_const}, amount: returned.count) if returned.any? && controller.creatures.by_type(#{type.inspect}).any?
          RUBY
        end
      end
    end
  end
end
