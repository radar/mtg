module Magic
  module Cards
    class GazeOfGranite < Sorcery
      card_name "Gaze of Granite"
      cost x: 1, black: 2, green: 1

      def resolve!(value_for_x:)
        Permanent.move_together(battlefield.permanents.reject(&:land?).select { |permanent| permanent.mana_value <= value_for_x }) { destroy(_1) }
      end
    end
  end
end