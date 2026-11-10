# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "~ has hexproof as long as it's untapped." A `KeywordGrant` on the permanent itself while the condition holds
      # (Illusion Spinners). Only plain single-word keywords; the condition goes through `Condition.parse`.
      class ConditionalKeyword < Data.define(:keyword, :condition)
        include Rule

        KEYWORDS = ["flying", "hexproof", "haste", "vigilance", "reach", "lifelink", "deathtouch", "menace", "trample", "indestructible", "double strike", "first strike"].freeze
        LINE = /\A~ has (?<keyword>#{KEYWORDS.join("|")}) as long as (?<condition>[^,.]+)\.?\z/
        # "During your turn, ~ has first strike." (Feisty Spikeling)
        DURING_TURN = /\ADuring your turn, ~ has (?<keyword>#{KEYWORDS.join("|")})\.?\z/

        def self.parse(line)
          if (m = DURING_TURN.match(line))
            return new(keyword: m[:keyword], condition: Condition.parse("it's your turn"))
          end
          return unless (m = LINE.match(line))

          condition = Condition.parse(m[:condition].sub(/\Ait's /, "~ is ")) or return
          new(keyword: m[:keyword], condition:)
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "ConditionalKeyword"

        def class_source(name)
          "class #{name} < Abilities::Static::KeywordGrant\n  keyword_grants Keywords::#{keyword.upcase.tr(' ', '_')}\n  conditions { #{condition} }\n  def applicable_targets = [source]\nend\n"
        end
      end
    end
  end
end
