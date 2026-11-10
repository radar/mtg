# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "You may cast this spell as though it had flash if you control a Faerie." -> `flash?` is true while its
      # caster controls a permanent of that subtype (Illusion Spinners).
      class FlashIfControl < Data.define(:type)
        include Rule

        LINE = /\AYou may cast ~ as though it had flash if you control an? (?<type>[A-Z][\w-]*)\.?\z/

        def self.parse(line)
          return unless (m = LINE.match(line)) && Types::Creatures.values.include?(m[:type])

          new(type: m[:type])
        end

        def body_source
          <<~RUBY
            # You may cast this spell as though it had flash if you control a #{type}.
            def flash?
              super || game.battlefield.controlled_by(controller || owner).any? { |permanent| permanent.type?(#{type.inspect}) }
            end
          RUBY
        end
      end
    end
  end
end
