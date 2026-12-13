# frozen_string_literal: true

module Magic
  module Questions
    # Pay a mana cost. `cost` is the cost as a symbol hash (`{ generic: 1, green: 1 }`, hybrid symbols as
    # `black_or_blue:`), copied so the question stays plain data. `available` is the mana the player can spend
    # on it right now (the pool, plus restricted mana this use may spend). `options` are the permanents with
    # an untapped mana ability the player could activate while paying (rule 601.2g).
    #
    # The answer is one of:
    #   - `:auto`: the engine picks the mana (`Costs::Mana#auto_pay`).
    #   - a payment hash in the shape `pay_mana` takes (`{ generic: { green: 1 }, green: 1 }`). A hybrid symbol is
    #     paid by naming the colour spent (`{ blue: 1 }` for {B/U}); X by `x: { red: 2 }`. The cost itself checks
    #     the hash as it is paid.
    #   - either of those with a `tap:` list first: `{ tap: [forest, [city_of_brass, :red]] }` (then `:auto`) or
    #     `{ tap: [forest], green: 1 }`. Each entry is a permanent from `options`, or `[permanent, colour]` when
    #     its mana ability makes a choice. Those mana abilities are activated before anything is paid.
    class ManaPayment < Question
      PAYMENT_KEYS = [:tap, :generic, :x, *Magic::Mana::COST_SYMBOLS].freeze

      attr_reader :cost, :available

      def initialize(cost:, available: {}, **)
        super(**)
        @cost = cost.dup
        @available = available.to_h.dup
      end

      # The hybrid symbols in the cost ({B/U} is `:black_or_blue`), each paid by naming one of its colours.
      def hybrid_symbols = cost.keys.select { |key| key.to_s.include?("_or_") }

      def invalid_reason(answer)
        return nil if answer == :auto
        return "expected :auto or a payment Hash, got #{answer.inspect}" unless answer.is_a?(Hash)

        unknown = answer.keys - PAYMENT_KEYS
        return "unknown payment keys #{unknown.inspect}" if unknown.any?

        tap_reason(answer.fetch(:tap, []))
      end

      private

      def tap_reason(tap)
        return "tap: must be an Array, got #{tap.inspect}" unless tap.is_a?(Array)

        permanents = tap.map { |entry| entry.is_a?(Array) ? entry.first : entry }
        unknown = permanents.reject { |permanent| option?(permanent) }
        return "can't tap #{unknown.map { _1.respond_to?(:name) ? _1.name : _1 }.join(', ')} for mana here" if unknown.any?

        "tap: names the same permanent twice" if permanents.uniq.size != permanents.size
      end
    end
  end
end
