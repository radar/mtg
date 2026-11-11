# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "You may cast ~ from your graveyard by removing six counters from among creatures you control in addition to
      # paying its other costs." (Quilled Greatwurm.) The card permits its own cast from the graveyard
      # (`may_cast_from_graveyard?`, like Demonic Embrace) and, while there, has the
      # `Costs::RemoveCountersFromCreatures` additional cost (paid with `pay_remove_counters`), which `Actions::Cast`
      # insists on.
      class CastFromGraveyardRemovingCounters < Data.define(:amount)
        include Rule

        LINE = /\AYou may cast ~ from your graveyard by removing (?<amount>\w+) counters from among creatures you control in addition to paying its other costs\.?\z/i

        def self.parse(line)
          return unless (m = LINE.match(line))

          amount = Number.parse(m[:amount])
          new(amount:) if amount.is_a?(Integer)
        end

        def kinds = PERMANENT_KINDS + %i[instant sorcery]

        def body_source
          <<~RUBY
            def may_cast_from_graveyard? = zone&.graveyard? || false

            def additional_costs
              return [] unless zone&.graveyard?

              [Costs::RemoveCountersFromCreatures.new(#{amount})]
            end
          RUBY
        end
      end
    end
  end
end
