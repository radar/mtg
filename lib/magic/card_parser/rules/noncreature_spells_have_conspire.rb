# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Each noncreature spell you cast has conspire." (Raiding Schemes): a static ability answering
      # `grants_conspire?(card, player)`, which `Actions::Cast#conspire` accepts.
      class NoncreatureSpellsHaveConspire < Data.define
        include Rule

        LINE = /\AEach noncreature spell you cast has conspire\.?\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "GrantConspire"

        def class_source(name)
          <<~RUBY
            class #{name} < StaticAbility
              def grants_conspire?(card, player)
                !card.creature? && player == controller
              end
            end
          RUBY
        end
      end
    end
  end
end
