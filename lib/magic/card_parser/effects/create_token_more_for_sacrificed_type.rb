# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Create a Blood token. If you sacrificed an Angel this way, create a number of Blood tokens equal to its toughness
      # instead." (Shilgengar, Sire of Famine). Follows a "Sacrifice another creature" cost: the permanent sacrificed to
      # pay it is remembered by Costs::Sacrifice as `state[:last_sacrificed]`, and its toughness is still readable.
      class CreateTokenMoreForSacrificedType < Data.define(:token, :type, :stat)
        include Effect

        STATS = { "power" => "power", "toughness" => "toughness", "mana value" => "mana_value" }.freeze
        LINE = /\ACreate an? (?<token>Blood|Treasure|Food|Clue) token\. If you sacrificed an? (?<type>[A-Z][\w-]*) this way, create a number of \k<token> tokens equal to its (?<stat>#{STATS.keys.join('|')}) instead\.?\z/

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(token: m[:token], type: m[:type], stat: STATS.fetch(m[:stat]))
        end

        def resolve_call
          sacrificed = "#{THIS}.state[:last_sacrificed]"
          "create_token(token: Tokens::#{token}, amount: #{sacrificed}&.type?(#{type.inspect}) ? #{sacrificed}.#{stat} : 1)"
        end
      end
    end
  end
end
