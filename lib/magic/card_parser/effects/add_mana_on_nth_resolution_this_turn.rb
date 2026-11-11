# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "If this is the third time this ability has resolved this turn, add {R}{R}{R}{R}." (Soulbright Seeker). Follows
      # the ability's main effect. Each run records one resolution on the source (`trigger_once_this_turn!`, reset at
      # end of turn) keyed by the ability class, then adds the mana only when that count reaches the Nth.
      #
      # Also any plain effects instead of the mana: "If this is the second time this ability has resolved this turn,
      # all creatures you control gain deathtouch until end of turn." (Venom Connoisseur, a triggered ability).
      class AddManaOnNthResolutionThisTurn < Data.define(:nth, :mana, :effects)
        include Effect

        LINE = /\AIf this is the (?<nth>second|third|fourth|fifth) time this ability has resolved this turn, (?<rest>.+?)\.?\z/i
        MANA = /\Aadd (?<mana>(?:\{[^}]+\})+)\z/i
        NTH = { "second" => 2, "third" => 3, "fourth" => 4, "fifth" => 5 }.freeze

        def self.parse(text)
          return unless (m = LINE.match(text))

          nth = NTH.fetch(m[:nth].downcase)
          return new(nth:, mana: ManaCost.parse($~[:mana]), effects: []) if MANA.match(m[:rest])

          list = EffectList.parse(m[:rest]) or return
          return unless list.effects.all? { ConditionalEffect.plain?(_1) }

          new(nth:, mana: nil, effects: list.effects)
        end

        def definitions = effects.filter_map(&:definitions).uniq.join("\n").then { _1.empty? ? nil : _1 }

        def resolve_call
          record = "#{THIS}.trigger_once_this_turn!(self.class)"
          reached = "#{THIS}.triggered_once_keys_this_turn.count(self.class) == #{nth}"
          if mana
            mana_args = mana.map { |color, amount| "#{color}: #{amount}" }.join(", ")
            return "#{record}\ncontroller.add_mana(#{mana_args}) if #{reached}"
          end

          body = effects.map(&:resolve_call).join("\n").lines.map { "  #{_1.chomp}\n" }.join
          "#{record}\nif #{reached}\n#{body}end"
        end
      end
    end
  end
end
