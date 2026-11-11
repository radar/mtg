# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Each other creature you control has hexproof from each of its colors." (Tam, Mindful First-Year). A
      # `KeywordGrant` that works out the grant per creature: one `Keywords::HexproofFrom` for each color it has.
      class OtherCreaturesHexproofFromOwnColors
        include Rule

        LINE = /\AEach other creature you control has hexproof from each of its colors\.?\z/i

        def self.parse(line) = LINE.match?(line) ? new : nil

        def kinds = %i[creature]
        def hook = :static_abilities
        def class_base_name = "HexproofFromItsColors"

        def class_source(name)
          <<~RUBY
            class #{name} < Abilities::Static::KeywordGrant
              applicable_targets { source.controller.creatures - [source] }

              def keyword_grants_for(permanent)
                permanent.colors.map { Keywords::HexproofFrom.new(_1) }
              end
            end
          RUBY
        end
      end
    end
  end
end
