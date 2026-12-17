module Magic
  class Choice
    # "Look at the top five cards of your library and separate them into a face-down pile and a face-up pile. An
    # opponent chooses one of those piles. Put that pile into your hand and the other into your graveyard." (Curator of
    # Destinies). Answer with `game.resolve_choice!(face_down: [cards])` (the rest form the face-up pile); then an
    # opponent answers the `OpponentChoosesPile` choice. The engine has no hidden information, so "face down" is only
    # a label.
    class SeparateIntoPiles < Choice
      attr_reader :cards

      def initialize(actor:, amount:)
        super(actor: actor)
        @cards = chooser.library.first(amount)
      end

      def choices = cards

      def resolve!(face_down:)
        face_down = face_down.to_a
        invalid = face_down - cards
        raise ArgumentError, "#{invalid.first.name} is not one of the cards looked at" if invalid.any?

        game.choices.add(OpponentChoosesPile.new(actor: actor, face_down:, face_up: cards - face_down))
      end

      # The opponent picks a pile (`resolve!(pile: :face_down)` or `:face_up`): that pile goes to the separating
      # player's hand, the other to their graveyard.
      class OpponentChoosesPile < Choice
        attr_reader :piles

        def initialize(actor:, face_down:, face_up:)
          super(actor: actor)
          @opponent = game.opponents(actor.controller).first
          @piles = { face_down:, face_up: }
        end

        def chooser = @opponent

        def choices = piles.keys

        def resolve!(pile:)
          raise ArgumentError, "pile must be :face_down or :face_up" unless piles.key?(pile)

          piles.fetch(pile).each(&:move_to_hand!)
          piles.reject { |key, _| key == pile }.values.flatten.each(&:move_to_graveyard!)
        end
      end
    end
  end
end
