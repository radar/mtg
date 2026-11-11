# frozen_string_literal: true

module Magic
  class CardParser
    # "If there is an Elf card in your graveyard, each opponent loses 2 life and you gain 2 life."
    # (also "Then if ..."): plain effects that run only when the condition holds when the
    # sentence resolves. The effects can't be choice points or targeted; anything else is not parsed.
    #
    # "Create a 0/1 Plant token. If you control seven or more lands with different names, create a 2/2 Zombie token
    # instead." (The Necrobloom): the second sentence parses on its own with `instead` set; EffectList then folds it
    # into the effect before it, which becomes `otherwise` (it runs when the condition does not hold).
    class ConditionalEffect < Data.define(:condition, :effects, :otherwise, :instead)
      include Effect

      LINE = /\A(?:Then )?[Ii]f there is an? (?<type>[A-Z][a-z]+) card in your graveyard, (?<rest>.+)\z/

      # "If you control an Eldrazi, you gain 3 life." (any condition `Condition` knows; the "you control" ones).
      CONTROL = /\A(?:Then )?[Ii]f (?<condition>you control [^,]+), (?<rest>.+)\z/

      # "If a creature entered the battlefield under your control this turn, draw a card." (Thoughtweft Charge).
      THIS_TURN = /\A(?:Then )?[Ii]f (?<condition>a creature (?:died|entered the battlefield under your control) this turn|an opponent lost life this turn|it isn't your main phase), (?<rest>.+)\z/

      # "Draw a card if you control a blue permanent other than ~." (Ral, Monsoon Mage's -2): the condition trails the
      # effect. It names the source, so it is not a `Condition` (those also run in static abilities, where THIS is unset).
      OTHER_COLORED = /\A(?<rest>[^,]+?),? if you control an? (?<color>white|blue|black|red|green) permanent other than ~\.?\z/

      # "Exile target card from a graveyard. If it was a creature card, put a +1/+1 counter on ~ and you gain 1 life."
      # (Scavenging Ooze): the condition is on the earlier effect's target, read after it was exiled.
      TARGET_TYPE = /\A(?:Then )?[Ii]f it was an? (?<type>creature|land|artifact|enchantment|instant|sorcery) card, (?<rest>.+)\z/

      # "Create a 3/3 green Raccoon creature token if you control a creature with power 4 or greater." (Sylvan
      # Scavenging): a trailing "you control" condition, read like CONTROL.
      TRAILING_CONTROL = /\A(?<rest>[^,]+?) if (?<condition>you control [^,]+?)\.?\z/

      # "Then if enchanted creature has three or more +1/+1 counters on it, sacrifice ~." (Ordeal of Nylea, whose
      # trigger rewrites "it" to the enchanted creature).
      ATTACHED_COUNTERS = %r{\A(?:Then )?[Ii]f (?:enchanted|equipped) creature has (?<amount>\w+) or more (?<counter>[\w+/-]+) counters on it, (?<rest>.+)\z}

      INSTEAD = /,? instead\.?\z/

      def self.parse(sentence)
        if (m = TARGET_TYPE.match(sentence))
          condition = "target.#{m[:type]}?"
        elsif (m = LINE.match(sentence))
          condition = "controller.graveyard.cards.any? { |card| card.type?(#{m[:type].inspect}) }"
        elsif (m = CONTROL.match(sentence))
          condition = Condition.parse(m[:condition]) or return
        elsif (m = THIS_TURN.match(sentence))
          condition = Condition.parse(m[:condition]) or return
        elsif (m = ATTACHED_COUNTERS.match(sentence))
          counter = "Counters::#{Magic::Counters[m[:counter].downcase].name.split('::').last}"
          condition = "#{THIS}.attached_to&.counters&.of_type(#{counter})&.count.to_i >= #{Number.parse(m[:amount])}"
        elsif (m = OTHER_COLORED.match(sentence))
          condition = "battlefield.controlled_by(controller).any? { _1 != #{THIS} && _1.colors.include?(:#{m[:color]}) }"
        elsif (m = TRAILING_CONTROL.match(sentence))
          condition = Condition.parse(m[:condition]) or return
        else
          return
        end

        instead = m[:rest].match?(INSTEAD)
        list = EffectList.parse(m[:rest].sub(INSTEAD, "")) or return
        return unless list.effects.all? { plain?(_1) }

        new(condition:, effects: list.effects, instead:)
      end

      def initialize(condition:, effects:, otherwise: [], instead: false) = super

      # "If it was a creature card, ...": needs an earlier targeted effect for "it".
      def earlier_target? = condition.start_with?("target.")

      # This conditional replaces `replaced` (the plain effect before it) when the condition holds.
      def replacing(replaced) = with(otherwise: [replaced], instead: false)

      # "Then if it isn't your main phase, blight 2." (Dose of Dawnglow): blighting yourself adds its own choice when it
      # runs (`Effects::Blight#resolve_call`), so it may sit inside a condition.
      def self.plain?(effect)
        return effect.who == "you" if effect.is_a?(Effects::Blight)

        !effect.is_a?(OptionalEffect) && !effect.is_a?(self) && effect.choice_base.nil? && effect.target_choices.nil?
      end

      def definitions = (effects + otherwise).filter_map(&:definitions).uniq.join("\n").then { _1.empty? ? nil : _1 }

      def resolve_call
        body = ->(list) { list.map(&:resolve_call).join("\n").lines.map { "  #{_1.chomp}\n" }.join }
        return "if #{condition}\n#{body.(effects)}end" if otherwise.empty?

        "if #{condition}\n#{body.(effects)}else\n#{body.(otherwise)}end"
      end
    end
  end
end
