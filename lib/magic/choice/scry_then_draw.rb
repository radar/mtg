module Magic
  class Choice
    # "Target player scries X, then draws a card." The scrying player is the one who draws.
    class ScryThenDraw < Scry
      def resolve!(top: [], bottom: [])
        super
        chooser.draw!
      end

      # Declining the scry still draws.
      def decline!
        chooser.draw!
      end
    end
  end
end
