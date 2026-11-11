# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Each creature target opponent controls loses all abilities, becomes a Coward in addition to its other types,
      # and has base power and toughness 1/1." (Curious Colossus). No duration, so it lasts.
      class OpponentCreaturesBecome < Data.define(:type, :power, :toughness)
        include Effect

        LINE = %r{\AEach creature target opponent controls loses all abilities, becomes an? (?<type>[A-Z][\w-]*) in addition to its other types, and has base power and toughness (?<power>\d+)/(?<toughness>\d+)\.?\z}

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(type: m[:type], power: m[:power].to_i, toughness: m[:toughness].to_i)
        end

        def target_choices = "game.opponents(controller)"

        def resolve_call
          <<~RUBY.chomp
            target.creatures.each do |creature|
              creature.lose_all_abilities!
              creature.add_types(T::Creatures[#{type.inspect}], until_eot: false)
              creature.modify_base_power(#{power}, until_eot: false)
              creature.modify_base_toughness(#{toughness}, until_eot: false)
              creature.apply_continuous_effects!
            end
          RUBY
        end
      end
    end
  end
end
