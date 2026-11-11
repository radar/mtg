# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Target creature gets +3/-3 and loses all creature types until end of turn." (Nameless Inversion)
      class PumpAndLoseCreatureTypes < Data.define(:reference, :power, :toughness)
        include Effect

        LINE = %r{\A#{PermanentTarget::REFERENCE} gets (?<power>[+-]\d+)/(?<toughness>[+-]\d+) and loses all creature types until end of turn\.?\z}i

        def self.parse(text)
          return unless (m = LINE.match(text))
          return if m[:kind] && !PermanentTarget.creature?(m)

          new(reference: PermanentTarget.reference(m), power: m[:power].to_i, toughness: m[:toughness].to_i)
        end

        def target_choices = reference.choices
        def earlier_target? = reference.earlier_target?

        def resolve_call
          <<~RUBY.chomp
            pump #{reference.object}, #{power}, #{toughness}
            #{reference.object}.lose_creature_types!
          RUBY
        end
      end
    end
  end
end
