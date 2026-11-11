# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "~ becomes a 4/4 artifact creature until end of turn." / "~ becomes a 3/3
      # Elemental creature with haste until end of turn. It's still a land."
      #
      # "~ becomes a 3/3 creature with vigilance and all creature types. It's still a land." (Soulstone Sanctuary): no
      # duration, so it lasts for good; "all creature types" goes after the keywords.
      #
      # "you may have ~ become a 0/0 Elemental creature until end of turn" (Crawling Barrens): "have ~ become" after
      # "you may" (Rules::ActivatedAbility turns an untargeted "have it become" into "have ~ become").
      class BecomeCreature < Data.define(:power, :toughness, :types, :keywords, :until_eot, :all_types)
        include Effect

        CARD_TYPES = { "artifact" => "T::Artifact", "enchantment" => "T::Enchantment", "land" => "T::Land" }.freeze
        LINE = %r{\A(?:have )?~ becomes? an? (?<power>\d+)/(?<toughness>\d+) (?<types>(?:[\w-]+ )*?)creature(?: with (?<keywords>[\w ,]+?))?(?<eot> until end of turn)?\.?(?: It's still an? [\w ]+\.)?\z}i
        ALL_TYPES = /(?:,? and |\A)all creature types\z/

        def self.parse(text)
          return unless (m = LINE.match(text))

          types = m[:types].split.map do |word|
            next CARD_TYPES[word.downcase] if CARD_TYPES.key?(word.downcase)
            next "T::Creatures[#{word.inspect}]" if Types::Creatures.values.include?(word)
          end
          return if types.any?(&:nil?)

          phrase = m[:keywords]
          all_types = phrase&.match?(ALL_TYPES) || false
          phrase = phrase.sub(ALL_TYPES, "") if all_types
          keywords = phrase && !phrase.empty? ? Rules::Keywords.phrase(phrase) : []
          return unless keywords

          new(power: m[:power].to_i, toughness: m[:toughness].to_i, types:, keywords:, until_eot: !m[:eot].nil?, all_types:)
        end

        def resolve_call
          duration = until_eot ? "" : ", until_eot: false"
          lines = ["#{THIS}.become_creature!(power: #{power}, toughness: #{toughness}, types: [#{types.join(', ')}]#{duration})"]
          keywords.each do |keyword|
            lines << (until_eot ? "give_keyword #{THIS}, #{keyword.inspect}" : "#{THIS}.grant_keyword(Keywords.one(#{keyword.inspect}), until_eot: false)")
          end
          lines << "#{THIS}.gain_all_creature_types!" if all_types
          lines.join("\n")
        end
      end
    end
  end
end
