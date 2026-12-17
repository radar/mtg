module Magic
  module Cards
    SplitUp = Sorcery("Split Up") do
      cost generic: 1, white: 2
    end

    class SplitUp < Sorcery
      # Destroy all tapped creatures.
      class DestroyTapped < Mode
        def resolve!
          Permanent.move_together(battlefield.creatures.select(&:tapped?)) { destroy(_1) }
        end
      end

      # Destroy all untapped creatures.
      class DestroyUntapped < Mode
        def resolve!
          Permanent.move_together(battlefield.creatures.reject(&:tapped?)) { destroy(_1) }
        end
      end

      modes DestroyTapped, DestroyUntapped
      choose_modes 1
    end
  end
end
