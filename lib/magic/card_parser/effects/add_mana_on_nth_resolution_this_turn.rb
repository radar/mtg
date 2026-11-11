# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "If this is the third time this ability has resolved this turn, add {R}{R}{R}{R}." (Soulbright Seeker). Follows
      # the ability's main effect. Each run records one resolution on the source (`trigger_once_this_turn!`, reset at
      # end of turn) keyed by the ability class, then adds the mana only when that count reaches the Nth.
      class AddManaOnNthResolutionThisTurn < Data.define(:nth, :mana)
        include Effect

        LINE = /\AIf this is the (?<nth>second|third|fourth|fifth) time this ability has resolved this turn, add (?<mana>(?:\{[^}]+\})+)\.?\z/i
        NTH = { "second" => 2, "third" => 3, "fourth" => 4, "fifth" => 5 }.freeze

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(nth: NTH.fetch(m[:nth].downcase), mana: ManaCost.parse(m[:mana]))
        end

        def resolve_call
          mana_args = mana.map { |color, amount| "#{color}: #{amount}" }.join(", ")
          <<~RUBY.chomp
            source.trigger_once_this_turn!(self.class)
            controller.add_mana(#{mana_args}) if source.triggered_once_keys_this_turn.count(self.class) == #{nth}
          RUBY
        end
      end
    end
  end
end
