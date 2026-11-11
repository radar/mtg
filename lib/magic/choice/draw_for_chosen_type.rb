module Magic
  class Choice
    # "Choose a creature type. Draw a card for each permanent you control of that type." Answered with `creature_type:`.
    class DrawForChosenType < CreatureType
      def resolve!(creature_type:)
        controller.permanents.count { _1.type?(creature_type) }.times { controller.draw! }
      end
    end
  end
end
