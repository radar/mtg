# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "~ has hexproof as long as it's untapped." A `KeywordGrant` on the permanent itself while the condition holds
      # (Illusion Spinners). Only plain single-word keywords; the condition goes through `Condition.parse`.
      class ConditionalKeyword < Data.define(:keyword, :condition)
        include Rule

        KEYWORDS = %w[flying hexproof haste vigilance reach lifelink deathtouch menace trample indestructible].freeze
        LINE = /\A~ has (?<keyword>#{KEYWORDS.join("|")}) as long as (?<condition>[^,.]+)\.?\z/

        def self.parse(line)
          return unless (m = LINE.match(line))

          condition = Condition.parse(m[:condition].sub(/\Ait's /, "~ is ")) or return
          new(keyword: m[:keyword], condition:)
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "ConditionalKeyword"

        def class_source(name)
          "class #{name} < Abilities::Static::KeywordGrant\n  keyword_grants Keywords::#{keyword.upcase}\n  conditions { #{condition} }\n  def applicable_targets = [source]\nend\n"
        end
      end
    end
  end
end
