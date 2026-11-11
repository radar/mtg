module Magic
  class Choice
    # "Choose a creature type. Other permanents you control of that type gain hexproof and indestructible until end of
    # turn." Answered with `creature_type:`. The `actor` is the permanent that chose; it is left out ("other").
    class GrantKeywordsToChosenType < CreatureType
      def initialize(actor:, keywords:)
        super(actor:)
        @keywords = keywords
      end

      def resolve!(creature_type:)
        controller.permanents.each do |permanent|
          next if permanent == actor || !permanent.type?(creature_type)

          @keywords.each { give_keyword(permanent, _1) }
        end
      end
    end
  end
end
