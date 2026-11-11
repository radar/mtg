# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Choose a creature type. Other permanents you control of that type gain hexproof and indestructible until end of
      # turn." (Selfless Safewright)
      class GrantKeywordsToChosenType < Data.define(:keywords)
        include Effect

        LINE = /\AChoose a creature type\. Other permanents you control of that type gain (?<keywords>[\w ,]+?) until end of turn\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          keywords = Rules::Keywords.phrase(m[:keywords]) or return
          new(keywords:)
        end

        def choice_base = "Magic::Choice::GrantKeywordsToChosenType"
        def choice_class_name = "GrantToTypeChoice"
        def choice_args = "keywords: #{keywords.map(&:to_s).inspect}"
      end
    end
  end
end
