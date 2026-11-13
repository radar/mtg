# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Until end of turn, target creature gains "When ~ dies, return it to the battlefield tapped under its owner's
      # control with a +1/+1 counter on it."" (Undying Malice) and "Until end of turn, target creature gets +2/+0 and
      # gains "When ~ dies, return it to the battlefield tapped under its owner's control and you create a Treasure
      # token."" (Fake Your Own Death). The duration may also come last.
      #
      # The granted ability is a `register_turn_trigger` on the creature for `Events::CreatureDied` (cleared at
      # cleanup), queued on the stack like a printed dies trigger, so a player can respond to it (exile the card from
      # the graveyard). It belongs to the creature: its controller ("you") is the creature's last controller. The card
      # comes back only from the graveyard (a token doesn't); the effects after "and" (no targets) happen anyway.
      class GrantDiesReturn < Data.define(:reference, :power, :toughness, :tapped, :counter, :rest)
        include Effect

        RETURN = %r{When ~ dies, return it to the battlefield (?<returns_tapped>tapped )?under its owner's control(?: with an? (?<counter>\+1/\+1) counter on it)?(?: and (?<rest>[^"]+?))?\.?}i
        LINE = %r{\A(?<lead>Until end of turn, )?#{PermanentTarget::REFERENCE} (?:gets? (?<power>[+-]\d+)/(?<toughness>[+-]\d+) and )?gains? "#{RETURN}"(?<trail> until end of turn)?\.?\z}i

        def self.parse(text)
          return unless (m = LINE.match(text))
          return unless m[:lead].nil? ^ m[:trail].nil?
          return if m[:kind] && !PermanentTarget.creature?(m)

          rest = nil
          if m[:rest]
            sentence = m[:rest].sub(/\Ayou /i, "")
            rest = EffectList.parse("#{sentence[0].upcase}#{sentence[1..]}.") or return
            return if rest.targeted?
          end
          new(reference: PermanentTarget.reference(m), power: m[:power]&.to_i, toughness: m[:toughness]&.to_i,
              tapped: !m[:returns_tapped].nil?, counter: m[:counter], rest:)
        end

        def target_choices = reference.choices
        def earlier_target? = reference.earlier_target?
        def optional_target? = !!reference.optional

        def definitions
          args = ["game:", "card:", "from_zone: zone"]
          args << "enters_tapped: true" if tapped
          args << "counters: { #{counter.inspect} => 1 }" if counter
          # The trigger resolves from the stack, so the card is in the graveyard by then unless something moved it
          # (exiled in response: it doesn't come back). Only with `queue_triggers: false` does it run as the creature
          # dies, maybe before its card reaches the graveyard (like DeathReturn), so wait for the card to arrive.
          call = [
            "card = actor.card",
            "come_back = ->(zone) { Permanent.put_onto_battlefield(#{args.join(', ')}) }",
            "if card.zone&.graveyard?",
            "  come_back.call(card.zone)",
            "elsif !actor.token? && !game.queue_triggers?",
            "  OnCardMoved.listen(game:, card:) { |zone| come_back.call(zone) if zone.graveyard? }",
            "end"
          ]
          call << "returned_effects" if rest
          body = "def should_perform? = this?\n\ndef call\n#{call.map { "  #{_1}\n" }.join}end\n"
          body += "\n#{rest.trigger_source(entry: 'returned_effects')}" if rest
          "class GrantedDiesReturnTrigger < TriggeredAbility\n#{body.gsub(/^(?=.)/, '  ')}end\n"
        end

        def resolve_call
          target = reference.object
          lines = []
          lines << "pump #{target}, #{power}, #{toughness}" if power
          lines << "#{target}.register_turn_trigger(Events::CreatureDied, GrantedDiesReturnTrigger)"
          lines.join("\n")
        end
      end
    end
  end
end
