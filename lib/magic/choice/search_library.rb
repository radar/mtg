module Magic
  class Choice
    class SearchLibrary < Choice
      extend TargetNormalizer

      attr_reader :enters_tapped, :reveal, :to_zone, :choices, :upto, :prompt
      def initialize(actor:, filter:, enters_tapped: false, reveal: false, upto: 1, to_zone:, prompt: nil)
        @prompt = prompt
        @upto = upto
        @reveal = reveal
        @to_zone = to_zone
        @choices = actor.controller.library.filter(filter)
        super(actor: actor)
        @enters_tapped = enters_tapped
      end

      def resolve!(targets:)
        raise ArgumentError, "can search for at most #{upto} cards, got #{targets.size}" if targets.size > upto

        case to_zone
        when :battlefield
          targets.map do |target|
            target.resolve!(enters_tapped: enters_tapped)
          end
        when :hand
          reveal_cards targets if reveal
          targets.map do |target|
            target.move_to_hand!
          end
        when :graveyard
          # "search your library for a card, put that card into your graveyard, then shuffle" (Vile Entomber).
          targets.map(&:move_to_graveyard!)
        when :exile_with_source
          # "search your library for an artifact card, exile it, then shuffle" (Hoarding Dragon): the permanent
          # remembers the card (`exiled_cards`) for "the exiled card".
          targets.each { |target| actor.exile_with_this!(target) }
        when :top
          # "...then shuffle and put that card on top": shuffle first, then move it to the top.
          reveal_cards targets if reveal
          chooser.shuffle!
          targets.each { |target| target.move_zone!(to: chooser.library) }
          return targets
        end.tap { chooser.shuffle! }
      end

      # Failing to find (or declining) still shuffles the library.
      def decline! = chooser.shuffle!

      normalize_targets :resolve!
    end
  end
end
