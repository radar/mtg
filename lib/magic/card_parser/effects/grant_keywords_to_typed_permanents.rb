# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Treefolk and Forests you control gain indestructible until end of turn." (Sapling Nursery). Every
      # permanent you control with any of the listed subtypes (creature or land types alike) is given the
      # keywords as the effect resolves.
      class GrantKeywordsToTypedPermanents < Data.define(:types, :keywords)
        include Effect

        LINE = /\A(?<types>(?-i:[A-Z][a-z]+)s?(?:,? (?:and )?(?-i:[A-Z][a-z]+)s?)+) you control gains? (?<keywords>[\w ,]+?) until end of turn\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          keywords = Rules::Keywords.phrase(m[:keywords]) or return
          types = m[:types].split(/,? (?:and )?/).map { _1.delete_suffix("s") }
          new(types:, keywords:)
        end

        def resolve_call
          lines = ["controller.permanents.by_type(#{types.map(&:inspect).join(', ')}).each do |permanent|"]
          keywords.each { lines << "  give_keyword permanent, #{_1.inspect}" }
          lines << "end"
          lines.join("\n")
        end
      end
    end
  end
end
