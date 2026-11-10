# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "As long as there are seven or more cards in your graveyard, ~ gets +3/+3 and has "{R}: ~ gets +1/+0 until end
      # of turn."" (Fledgling Dragon). Two static abilities that share the condition (see merge): the stat change, and a
      # `GrantActivatedAbilities` handing ~ the quoted activated ability (parsed by `ActivatedAbility`).
      class ConditionalBuffAndAbility < Data.define(:condition, :power, :toughness, :ability, :part)
        include Rule

        LINE = %r{\AAs long as (?<condition>[^,]+), ~ gets (?<power>[+-]\d+)/(?<toughness>[+-]\d+) and has "(?<ability>[^"]+)"\.?\z}

        def self.parse(line)
          return unless (m = LINE.match(line))

          condition = Condition.parse(m[:condition]) or return
          ability = ActivatedAbility.parse(m[:ability]) or return
          new(condition:, power: m[:power].to_i, toughness: m[:toughness].to_i, ability:, part: nil)
        end

        def self.merge(rules) = rules.flat_map { [_1.with(part: :buff), _1.with(part: :grant)] }

        def kinds = %i[creature]
        def hook = :static_abilities
        def class_base_name = part == :buff ? "ConditionalBuff" : "ConditionalAbilityGrant"

        def class_source(name)
          return buff_source(name) if part == :buff

          <<~RUBY
            #{ability.class_source("GrantedActivatedAbility")}
            class #{name} < Abilities::Static::GrantActivatedAbilities
              attr_reader :source

              conditions { #{condition} }

              def applies_to?(permanent) = permanent == source

              def granted_abilities = [GrantedActivatedAbility]
            end
          RUBY
        end

        private

        def buff_source(name)
          <<~RUBY
            class #{name} < Abilities::Static::PowerAndToughnessModification
              modify power: #{power}, toughness: #{toughness}
              applicable_targets { [source] }
              conditions { #{condition} }
            end
          RUBY
        end
      end
    end
  end
end
