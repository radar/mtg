# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "~ is the chosen type in addition to its other types." (Adaptive Automaton: the type `Rules::ChooseCreatureType`
      # stored on the permanent) and "As long as ~ has three or more +1/+1 counters on it, it has flying and is a Knight
      # in addition to its other types." (Skyknight Squire): a `TypeGrant` on the permanent itself, plus a
      # `KeywordGrant` for "has <keywords> and", both under the leading condition if there is one.
      class SelfTypeGrant < Data.define(:creature_type, :keywords, :condition)
        include Rule

        LINE = /\A(?:As long as (?<condition>[^,]+), (?:it|~)|~) (?:has (?<keywords>[\w ,]+?) and )?is (?:the (?<chosen>chosen type)|an? (?<type>[A-Z][\w-]*)) in addition to its other types\.?\z/

        def self.parse(line)
          return unless (m = LINE.match(line))

          keywords = []
          if m[:keywords]
            keywords = Keywords.phrase(m[:keywords]) or return
          end
          if m[:condition]
            condition = Condition.parse(m[:condition]) or return
          end
          new(creature_type: m[:chosen] ? :chosen : CreatureType.singular(m[:type]), keywords:, condition:)
        end

        def kinds = %i[creature]
        def hook = :static_abilities
        def class_base_name = "SelfTypeGrant"
        def hook_names(name) = keywords.any? ? [name, "#{name}Keywords"] : [name]

        def class_source(name)
          grants = creature_type == :chosen ? "def type_grants = [source.chosen_creature_type].compact" : "type_grants #{creature_type.inspect}"
          conditions = condition ? "  conditions { #{condition} }\n" : ""
          source = "class #{name} < Abilities::Static::TypeGrant\n  #{grants}\n#{conditions}  def applicable_targets = [source]\nend\n"
          return source if keywords.empty?

          keyword_grants = keywords.map { "Keywords::#{_1.upcase}" }.join(", ")
          "#{source}\nclass #{name}Keywords < Abilities::Static::KeywordGrant\n  keyword_grants #{keyword_grants}\n#{conditions}  def applicable_targets = [source]\nend\n"
        end
      end
    end
  end
end
