module Magic
  module Cards
    PartInFriendship = Enchantment("Part in Friendship") do
      cost generic: 4, green: 1
    end

    class PartInFriendship < Enchantment
      class CreatureDiesTrigger < TriggeredAbility::OncePerTurn
        def should_perform?
          you? && !event.permanent.token?
        end

        def call
          library = controller.library
          found = library.find { _1.type?("Creature") }
          revealed = library.take_while { !_1.equal?(found) }
          reveal_cards [*revealed, found].compact
          # "If its mana value is less than or equal to the number of lands you control, put it onto the battlefield.
          # Otherwise, put it into your hand."
          if found && found.mana_value <= controller.lands.count
            found.resolve!
          else
            found&.move_to_hand!
          end
          revealed.shuffle.each do |card|
            library.remove(card)
            library.push(card)
          end
        end
      end

      def event_handlers = super.merge({ Events::CreatureDied => CreatureDiesTrigger }) { |_, old, new| [*old, *new] }
    end
  end
end
