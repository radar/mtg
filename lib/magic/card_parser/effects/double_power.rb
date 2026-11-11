# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Until end of turn, double target creature's power and it gains first strike."
      # "Double target creature's power until end of turn." (Bulk Up)
      # Adds the creature's current power to itself until end of turn.
      class DoublePower < Data.define(:reference, :keywords)
        include Effect

        LINE = /\A(?:Until end of turn, )?double #{PermanentTarget::REFERENCE}'s power(?: until end of turn)?(?: and it gains (?<with>#{Pump::KEYWORDS}))?\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          keywords = m[:with] ? (Rules::Keywords.phrase(m[:with]) or return) : []
          new(reference: PermanentTarget.reference(m), keywords:)
        end

        def target_choices = reference.choices
        def earlier_target? = reference.earlier_target?

        def resolve_call
          target = reference.object
          lines = ["pump #{target}, #{target}.power, 0"]
          keywords.each { lines << "give_keyword #{target}, #{_1.inspect}" }
          lines.join("\n")
        end
      end
    end
  end
end
