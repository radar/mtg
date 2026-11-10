# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "The owner of target nonland permanent puts it into their library second from the top or on the bottom." (Deem
      # Inferior). The permanent leaves the battlefield when its owner picks the position, so the effect adds a Choice
      # whose chooser is the owner.
      class OwnerPutsIntoLibrary < Data.define(:kind)
        include Effect

        LINE = /\AThe owner of target (?<kind>nonland permanent|permanent|creature|artifact|enchantment) puts it into their library second from the top or on the bottom\.?\z/i

        def self.parse(text)
          new(kind: $~[:kind].downcase) if LINE.match(text)
        end

        def target_choices
          case kind
          when "nonland permanent" then "battlefield.nonland"
          when "permanent" then "battlefield.permanents"
          when "creature" then "battlefield.creatures"
          when "artifact" then "battlefield.by_any_type('Artifact')"
          else "battlefield.by_any_type('Enchantment')"
          end
        end

        def definitions
          <<~RUBY
            # The owner picks second from the top or the bottom.
            class LibraryPositionChoice < Magic::Choice
              attr_reader :target

              def initialize(actor:, target:)
                super(actor:)
                @target = target
              end

              def chooser = target.owner

              def choices = %i[second bottom]

              def resolve!(position:)
                raise ArgumentError, "choose :second or :bottom" unless choices.include?(position)

                library = target.owner.library
                target.move_zone!(to: library)
                return if target.copy? || target.token?

                move_card(target.card, to: library, placement: position == :second ? [1, library.count].min : library.count)
              end
            end
          RUBY
        end

        def resolve_call = "game.choices.add(LibraryPositionChoice.new(actor: #{THIS}, target: target))"
      end
    end
  end
end
