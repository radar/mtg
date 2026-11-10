# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "As long as ~ has eight or more +1/+1 counters on it, it's a 0/0 creature in addition to its other types and it
      # has annihilator 2." (Idol of False Gods). Four parts that share the condition (see merge): a `TypeGrant` of
      # Creature, base power and toughness (`CharacteristicSetting`), a `KeywordGrant` of the keyword, and (for
      # annihilator) the attack trigger, which reads the granted keyword.
      class ConditionalCreature < Data.define(:condition, :power, :toughness, :amount, :part)
        include Rule

        LINE = /\AAs long as (?<condition>[^,]+), it's an? (?<power>\d+)\/(?<toughness>\d+) creature in addition to its other types and it has annihilator (?<amount>\d+)\.?\z/

        def self.parse(line)
          return unless (m = LINE.match(line))

          condition = Condition.parse(m[:condition]) or return
          new(condition:, power: m[:power].to_i, toughness: m[:toughness].to_i, amount: m[:amount].to_i, part: nil)
        end

        def self.merge(rules) = rules.flat_map { |rule| %i[type stats keyword trigger].map { rule.with(part: _1) } }

        def kinds = PERMANENT_KINDS
        def hook = part == :trigger ? :event_handlers : :static_abilities
        def handled_event = "Events::CreatureAttacked"
        def class_reference = part == :trigger ? "TriggeredAbility::Annihilator" : nil
        def class_base_name = { type: "ConditionalCreatureType", stats: "ConditionalCreatureStats", keyword: "ConditionalCreatureKeyword" }[part]

        def class_source(name)
          case part
          when :type
            "class #{name} < Abilities::Static::TypeGrant\n  type_grants T::Creature\n  conditions { #{condition} }\n  def applicable_targets = [source]\nend\n"
          when :stats
            "class #{name} < Abilities::Static::CharacteristicSetting\n  sets_base_power_and_toughness #{power}, #{toughness}\n  conditions { #{condition} }\n  def applicable_targets = [source]\nend\n"
          when :keyword
            "class #{name} < Abilities::Static::KeywordGrant\n  keyword_grants Keywords::Annihilator.new(#{amount})\n  conditions { #{condition} }\n  def applicable_targets = [source]\nend\n"
          end
        end
      end
    end
  end
end
