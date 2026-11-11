# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # Kellan, Planar Trailblazer's levels, with no duration (they last):
      #
      #   If ~ is a Scout, it becomes a Human Faerie Detective and gains "Whenever ~ deals combat damage to a player, ..."
      #   If ~ is a Detective, it becomes a 3/2 Human Faerie Rogue and gains double strike.
      #
      # The creature types are replaced (`become_creature_type!`), a "P/T" sets the base power and toughness, keywords
      # are granted for good, and a quoted trigger (any `Rules::Trigger` line that is an event handler) is added with
      # `Permanent#grant_trigger!`. Nothing happens unless the permanent has the required type.
      class BecomesTypeAndGains < Data.define(:required_type, :types, :power, :toughness, :keywords, :trigger)
        include Effect

        LINE = %r{\AIf ~ is an? (?<required>[A-Z][\w-]*), it becomes an? (?:(?<power>\d+)/(?<toughness>\d+) )?(?<types>[A-Z][\w-]*(?: [A-Z][\w-]*)*) and gains (?:"(?<trigger>[^"]+)"|(?<keywords>[a-z][\w ,]*?))\.?\z}

        def self.parse(text)
          return unless (m = LINE.match(text))

          types = m[:types].split
          return unless [*types, m[:required]].all? { Types::Creatures.values.include?(_1) }

          keywords = m[:keywords] ? Rules::Keywords.phrase(m[:keywords]) : []
          return unless keywords

          if m[:trigger]
            trigger = Rules::Trigger.parse(m[:trigger])
            return unless trigger && trigger.hook == :event_handlers
          end
          new(required_type: m[:required], types:, power: m[:power]&.to_i, toughness: m[:toughness]&.to_i, keywords:, trigger:)
        end

        def definitions = trigger&.class_source("GrantedTrigger")

        def resolve_call
          lines = ["#{THIS}.become_creature_type!(#{types.map { "T::Creatures[#{_1.inspect}]" }.join(', ')})"]
          if power
            lines << "#{THIS}.modify_base_power(#{power}, until_eot: false)"
            lines << "#{THIS}.modify_base_toughness(#{toughness}, until_eot: false)"
          end
          keywords.each { lines << "#{THIS}.grant_keyword(Keywords.one(#{_1.inspect}), until_eot: false)" }
          lines << "#{THIS}.grant_trigger!(#{trigger.handled_event}, GrantedTrigger)" if trigger
          lines << "#{THIS}.apply_continuous_effects!"
          "if #{THIS}.types.include?(T::Creatures[#{required_type.inspect}])\n#{lines.join("\n").gsub(/^/, '  ')}\nend"
        end
      end
    end
  end
end
