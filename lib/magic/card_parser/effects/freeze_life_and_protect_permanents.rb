# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Until end of turn, your life total can't change, and permanents you control gain hexproof and indestructible."
      # (Flare of Fortitude). The life total is frozen with `Player#freeze_life_total_until_eot!`; the keywords go on
      # every permanent controlled when it resolves.
      class FreezeLifeAndProtectPermanents < Data.define(:keywords)
        include Effect

        LINE = /\AUntil end of turn, your life total can't change, and permanents you control gain (?<keywords>\w+) and (?<last>\w+)\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(keywords: [m[:keywords].downcase.to_sym, m[:last].downcase.to_sym])
        end

        def resolve_call
          "controller.freeze_life_total_until_eot!\n" \
            "controller.permanents.each { |permanent| #{keywords.map { "give_keyword(permanent, #{_1.inspect})" }.join("; ")} }"
        end
      end
    end
  end
end
