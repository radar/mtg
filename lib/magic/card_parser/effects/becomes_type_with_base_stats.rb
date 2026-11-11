# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "~ becomes a Kithkin Scout with base power and toughness 2/3." (Figure of Fable). No duration, so it lasts. The
      # creature types are replaced by the listed ones (`Permanent#become_creature_type!`) and the base power and
      # toughness are set.
      class BecomesTypeWithBaseStats < Data.define(:types, :power, :toughness)
        include Effect

        LINE = %r{\A~ becomes an? (?<types>[A-Z][\w-]*(?: [A-Z][\w-]*)*) with base power and toughness (?<power>\d+)/(?<toughness>\d+)\.?\z}

        def self.parse(text)
          return unless (m = LINE.match(text))

          types = m[:types].split
          return unless types.all? { Types::Creatures.values.include?(_1) }

          new(types:, power: m[:power].to_i, toughness: m[:toughness].to_i)
        end

        def resolve_call
          creature_types = types.map { "T::Creatures[#{_1.inspect}]" }.join(", ")
          <<~RUBY.chomp
            #{THIS}.become_creature_type!(#{creature_types})
            #{THIS}.modify_base_power(#{power}, until_eot: false)
            #{THIS}.modify_base_toughness(#{toughness}, until_eot: false)
            #{THIS}.apply_continuous_effects!
          RUBY
        end
      end
    end
  end
end
