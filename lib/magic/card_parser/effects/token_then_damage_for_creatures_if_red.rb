# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Create a 2/1 white Cat Warrior creature token. When you do, if you control a red permanent other than ~, he
      # deals damage equal to the number of creatures you control to any target." (Ajani, Nacatl Pariah's 0). The two
      # sentences are one effect (`SPAN` keeps them together in EffectList). The reflexive trigger is a resolution-time
      # `DamageChoice` (any target), queued only when you control a red permanent besides the source. It counts
      # creatures when it resolves, so the new token is included.
      class TokenThenDamageForCreaturesIfRed < Data.define(:token)
        include Effect

        SPAN = /(?<create>Create [^.]+)\. When you do, if you control a red permanent other than ~, (?:he|~) deals damage equal to the number of creatures you control to any target\./i
        LINE = /\A#{SPAN}\z/

        def self.parse(text)
          return unless (m = LINE.match(text))

          token = CreateToken.parse("#{m[:create]}.") or return
          new(token:)
        end

        def definitions
          [token.definitions, <<~RUBY].compact.join("\n")
            class DamageChoice < Magic::Choice::Targeted
              def choices = game.any_target

              def choice_amount = 1

              def resolve!(target:)
                deal_damage(battlefield.controlled_by(controller).creatures.count, to: target)
              end
            end
          RUBY
        end

        def resolve_call
          <<~RUBY.chomp
            #{token.resolve_call}
            if battlefield.controlled_by(controller).any? { _1 != #{THIS} && _1.colors.include?(:red) }
              game.reflexive_trigger!(DamageChoice.new(actor: #{THIS}))
            end
          RUBY
        end
      end
    end
  end
end
