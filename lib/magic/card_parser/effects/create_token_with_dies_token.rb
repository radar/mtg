# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Create a 3/3 blue Fish creature token with "When this token dies, create a 6/6 blue Whale creature token with
      # 'When this token dies, create a 9/9 blue Kraken creature token.'"" (Reef Worm). The token's dies trigger creates
      # the next token, which may carry its own dies trigger, so the effect nests: `inner` is a CreateToken or another
      # CreateTokenWithDiesToken.
      class CreateTokenWithDiesToken < Data.define(:token, :inner)
        include Effect

        LINE = /\A(?<head>Create .+?) with "When this token dies, (?<inner>.+)"\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          token = CreateToken.parse("#{m[:head]}.") or return
          inner_text = m[:inner].tr("'", '"')
          inner = parse(inner_text) || CreateToken.parse(inner_text) or return
          new(token:, inner:)
        end

        def resolve_call = token.resolve_call

        def definitions
          [inner.definitions, token.definitions.sub(/end\n\z/, "  def death_triggers = [#{token.token_const}::DiesTrigger]\nend\n"), <<~RUBY].join("\n")
            class #{token.token_const}
              # "When this token dies, create a token."
              class DiesTrigger < TriggeredAbility::Death
                def call = #{inner.resolve_call}
              end
            end
          RUBY
        end
      end
    end
  end
end
