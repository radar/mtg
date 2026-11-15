# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Exile ~ with three time counters on it." as the last sentence of an instant or sorcery with suspend (Inspiring
      # Refrain): as it finishes resolving the spell goes to exile with that many time counters instead of the graveyard,
      # so its suspend upkeep trigger casts it again (`Card#exile_with_time_counters`, `Cast#move_after_resolving`).
      class ExileThisWithTimeCounters < Data.define(:amount)
        include Effect

        LINE = /\AExile ~ with (?<n>\w+) time counters? on it\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          amount = Number.parse(m[:n])
          new(amount:) if amount.is_a?(Integer) && amount.positive?
        end

        def resolve_call = "#{THIS}.exile_with_time_counters = #{amount}"
      end
    end
  end
end
