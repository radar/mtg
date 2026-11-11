# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "~ becomes a Kithkin Scout with base power and toughness 2/3." (Figure of Fable). No duration, so it lasts. The
      # creature types are replaced by the listed ones (`Permanent#become_creature_type!`) and the base power and
      # toughness are set.
      #
      # "If ~ is a Scout, it becomes a Kithkin Soldier with base power and toughness 4/5." (Figure of Fable's second
      # level) only does anything while the permanent has the required creature type.
      class BecomesTypeWithBaseStats < Data.define(:types, :power, :toughness, :required_type)
        include Effect

        LINE = %r{\A(?:If ~ is an? (?<required>[A-Z][\w-]*), it|~) becomes an? (?<types>[A-Z][\w-]*(?: [A-Z][\w-]*)*) with base power and toughness (?<power>\d+)/(?<toughness>\d+)\.?\z}

        def self.parse(text)
          return unless (m = LINE.match(text))

          types = m[:types].split
          return unless types.all? { Types::Creatures.values.include?(_1) }
          return if m[:required] && !Types::Creatures.values.include?(m[:required])

          new(types:, power: m[:power].to_i, toughness: m[:toughness].to_i, required_type: m[:required])
        end

        def resolve_call
          creature_types = types.map { "T::Creatures[#{_1.inspect}]" }.join(", ")
          body = <<~RUBY.chomp
            #{THIS}.become_creature_type!(#{creature_types})
            #{THIS}.modify_base_power(#{power}, until_eot: false)
            #{THIS}.modify_base_toughness(#{toughness}, until_eot: false)
            #{THIS}.apply_continuous_effects!
          RUBY
          return body unless required_type

          "if #{THIS}.types.include?(T::Creatures[#{required_type.inspect}])\n#{body.gsub(/^/, "  ")}\nend"
        end
      end
    end
  end
end
