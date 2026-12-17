module Magic
  module Abilities
    module Static
      # 612.2. Use semantic words, never string substitution on a name.
      # Land types use Types::Lands classes, creature types use their
      # canonical strings, and colors use symbols.
      class TextChange < StaticAbility
        layer 3
        attr_reader :source

        def self.words(from, to)
          pair = [from, to]
          valid = pair.all? { %i[white blue black red green].include?(_1) } ||
            pair.all? { _1.is_a?(Class) && _1 < Types::Lands::BasicLand } ||
            pair.all? { Types::Creatures.values.include?(_1) }
          raise ArgumentError, "Choose two words of the same kind" unless valid

          pair.freeze
        end

        def self.replaces(from, to)
          pair = words(from, to)
          define_method(:replacement) { pair }
        end

        def applies_to?(target) = applicable_targets.include?(target)
      end
    end
  end
end
