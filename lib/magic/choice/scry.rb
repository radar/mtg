module Magic
  class Choice
    class Scry < Choice
      def requires_original_player? = true

      attr_reader :player, :amount

      # `player:` is the scrying player when it is not the actor's controller ("Target player scries X").
      def initialize(actor:, amount: 1, player: nil)
        @actor = actor
        @amount = amount
        @player = player
        super(actor: actor)
      end

      def chooser = @player || super

      def prompt = "Scry #{amount}: put any number of the top #{amount == 1 ? 'card' : "#{amount} cards"} of your library on the bottom and the rest on top in any order."

      def choices
        chooser.library.first(amount)
      end

      def resolve!(top: [], bottom: [])
        chooser.scry(amount:, top:, bottom:)
      end
    end
  end
end
