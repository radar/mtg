# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # A card in the graveyard moving itself, from a trigger that works from the graveyard
      # (`works_from_graveyard?`, which `Rules::Trigger` reads):
      #
      #   Return ~ from your graveyard to the battlefield.            (Flamewake Phoenix)
      #   Put ~ from your graveyard on top of your library.           (Gate Colossus, after "you may")
      #   Return ~ from your graveyard to the battlefield tapped.     (Sneaky Snacker)
      #   Return ~ from your graveyard to the battlefield tapped with two +1/+1 counters on it.
      class ReturnThisFromGraveyard < Data.define(:destination, :tapped, :counters)
        include Effect

        LINE = /\A(?:Return ~ from your graveyard to (?:the (?<battlefield>battlefield)(?<tapped> tapped)?(?: with (?<n>\w+) \+1\/\+1 counters? on it)?|your (?<hand>hand))|Put ~ from your graveyard on top of your library)\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(destination: m[:battlefield] ? :battlefield : (m[:hand] ? :hand : :top),
              tapped: !m[:tapped].nil?, counters: m[:n] ? Number.parse(m[:n]) : 0)
        end

        def works_from_graveyard? = true

        def resolve_call
          this = Effect::THIS
          extras = +""
          extras << ", enters_tapped: true" if tapped
          extras << %(, counters: { "+1/+1" => #{counters} }) if counters.positive?
          move = case destination
                 when :battlefield then "reanimate #{this}, controller: controller#{extras}"
                 when :hand then "#{this}.move_zone!(to: #{this}.owner.hand)"
                 else "#{this}.move_zone!(to: #{this}.owner.library)"
                 end
          "#{move} if #{this}.zone&.graveyard?"
        end
      end
    end
  end
end
