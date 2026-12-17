# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Sacrifice any number of creatures. Search your library and/or graveyard for a creature card with mana value less
      # than or equal to the number of creatures sacrificed this way and put it onto the battlefield. If you search your
      # library this way, shuffle." (The Hunger Tide Rises, chapter IV). The three sentences are one effect (`SPAN`
      # keeps them together in EffectList). Two chained choices: the sacrifices (`resolve_choice!(sacrifices: [...])`,
      # or `skip_choice!` for none), then the creature card. Declining the search still shuffles the library.
      class SacrificeAnyCreaturesThenSearchForCreature < Data.define
        include Effect

        SPAN = /Sacrifice any number of creatures\. Search your library and\/or graveyard for a creature card with mana value less than or equal to the number of creatures sacrificed this way and put it onto the battlefield\. If you search your library this way, shuffle\./i
        LINE = /\A#{SPAN}\z/

        def self.parse(text)
          new if LINE.match?(text)
        end

        def definitions
          <<~RUBY
            class FindCreatureChoice < Magic::Choice
              attr_reader :limit

              def initialize(actor:, limit:)
                super(actor: actor)
                @limit = limit
              end

              def prompt = "Put a creature card with mana value \#{limit} or less from your library or graveyard onto the battlefield."

              def choices = (library.to_a + graveyard.to_a).select { _1.creature? && _1.mana_value <= limit }

              def resolve!(target:)
                from_library = library.include?(target)
                target.return_to_battlefield!
                library.shuffle! if from_library
              end

              # Searching and finding nothing still shuffles the library.
              def decline! = library.shuffle!
            end

            class SacrificeAnyChoice < Magic::Choice
              def prompt = "Sacrifice any number of creatures."

              def choices = controller.creatures.to_a

              def resolve!(sacrifices: [])
                chosen = Array(sacrifices)
                raise ArgumentError, "choose only creatures you control" unless (chosen - choices).empty?

                Magic::Permanent.move_together(chosen, &:sacrifice!)
                game.add_choice(FindCreatureChoice.new(actor:, limit: chosen.size))
              end

              def decline! = game.add_choice(FindCreatureChoice.new(actor:, limit: 0))
            end
          RUBY
        end

        def resolve_call = "game.add_choice(SacrificeAnyChoice.new(actor: #{THIS}))"
      end
    end
  end
end
