module Magic
  class Choice
    # "Each opponent chooses a permanent they control of each permanent type and sacrifices the rest." (Liliana,
    # Dreadhorde General −9). `player` answers with `keep: { "Creature" => bears, "Land" => forest, ... }`, one
    # permanent of each type they control (one permanent may stand for several types), and sacrifices every other
    # permanent they control. Skipping keeps the first permanent of each type.
    class KeepOneOfEachPermanentType < Choice
      TYPES = %w[Artifact Battle Creature Enchantment Land Planeswalker].freeze

      attr_reader :player

      def initialize(actor:, player:)
        super(actor:)
        @player = player
      end

      def chooser = player
      def targets? = false
      def prompt = "Choose a permanent you control of each permanent type; sacrifice the rest."

      def permanents = game.battlefield.controlled_by(player).to_a

      # Each type `player` controls a permanent of, with those permanents.
      def choices = TYPES.to_h { |type| [type, permanents.select { _1.type?(type) }] }.reject { |_, list| list.empty? }

      def resolve!(keep:)
        unless keep.keys.sort == choices.keys.sort && keep.all? { |type, permanent| choices.fetch(type).include?(permanent) }
          raise ArgumentError, "keep one permanent of each of #{choices.keys.join(', ')}"
        end

        Permanent.move_together((permanents - keep.values), &:sacrifice!)
      end

      def decline! = resolve!(keep: choices.transform_values(&:first))
    end
  end
end
