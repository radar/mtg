# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Target creature you control connives X." (X from ", where X is ...") / "That creature connives."
      class ConniveTarget < Data.define(:reference, :amount)
        include Effect

        LINE = /\A#{PermanentTarget::REFERENCE} connives(?: (?<amount>\d+|\w+))?\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(reference: PermanentTarget.reference(m), amount: m[:amount] ? Number.parse(m[:amount]) : 1)
        end

        def target_choices = reference.choices
        def earlier_target? = reference.earlier_target?
        def resolve_call = "connive(#{reference.object}, amount: #{amount})"
      end
    end
  end
end
