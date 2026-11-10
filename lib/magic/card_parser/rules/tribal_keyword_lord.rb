# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Other Giants you control have double strike." A `KeywordGrant` over the controller's other
      # creatures of that type.
      class TribalKeywordLord < Data.define(:creature_type, :keyword)
        include Rule

        KEYWORDS = ConditionalKeyword::KEYWORDS + ["double strike", "first strike"]
        LINE = /\AOther (?<type>[A-Z][\w-]*) you control have (?<keyword>#{KEYWORDS.join("|")})\.?\z/

        def self.parse(line)
          return unless (m = LINE.match(line))

          new(creature_type: CreatureType.singular(m[:type]), keyword: m[:keyword])
        end

        def hook = :static_abilities
        def class_base_name = "KeywordGrant"

        def class_source(name)
          <<~RUBY
            class #{name} < Abilities::Static::KeywordGrant
              keyword_grants Keywords::#{keyword.upcase.tr(' ', '_')}

              def applicable_targets
                your.creatures.by_type(#{creature_type.inspect}) - [source]
              end
            end
          RUBY
        end
      end
    end
  end
end
