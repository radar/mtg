module Magic
  class Choice
    # "Choose exactly two creatures you control. You draw X cards and the chosen creatures get +X/+X and gain trample
    # until end of turn, where X is the difference between the chosen creatures' powers." (Spry and Mighty.) Not
    # targeted: the creatures are chosen as the spell resolves (`resolve!(targets: [a, b])`).
    class ChooseTwoCreaturesPowerDifference < Choice
      class InvalidChoice < StandardError; end

      def choices = battlefield.controlled_by(controller).creatures

      def resolve!(targets:)
        unless targets.size == 2 && targets.uniq.size == 2 && targets.all? { choices.include?(_1) }
          raise InvalidChoice, "choose exactly two creatures you control"
        end

        x = (targets[0].power - targets[1].power).abs
        draw_cards(x) if x.positive?
        targets.each do |creature|
          pump(creature, x, x)
          give_keyword(creature, :trample)
        end
      end
    end
  end
end
