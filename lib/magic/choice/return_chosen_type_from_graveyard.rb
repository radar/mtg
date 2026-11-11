module Magic
  class Choice
    # "Choose a creature type. Return all creature cards of the chosen type from your graveyard to the battlefield."
    # Answered with `creature_type:`.
    class ReturnChosenTypeFromGraveyard < CreatureType
      def resolve!(creature_type:)
        controller.graveyard.cards.select { _1.type?("Creature") && _1.type?(creature_type) }.each do |card|
          Permanent.put_onto_battlefield(game:, card:, owner: card.owner, controller:, from_zone: card.zone)
        end
      end
    end
  end
end
