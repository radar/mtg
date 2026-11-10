# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "All creatures have haste." A `KeywordGrant` over every creature on the battlefield.
      class AllCreaturesKeyword < Data.define(:keyword)
        include Rule

        LINE = /\AAll creatures have (?<keyword>#{TribalKeywordLord::KEYWORDS.join("|")})\.?\z/

        def self.parse(line)
          new(keyword: $~[:keyword]) if LINE.match(line)
        end

        def hook = :static_abilities
        def class_base_name = "KeywordGrant"

        def class_source(name)
          <<~RUBY
            class #{name} < Abilities::Static::KeywordGrant
              keyword_grants Keywords::#{keyword.upcase.tr(' ', '_')}

              def applicable_targets = battlefield.creatures
            end
          RUBY
        end
      end
    end
  end
end
