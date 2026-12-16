# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # A planeswalker's loyalty abilities: "+1: Draw a card. You lose 1 life.",
      # "−3: Destroy target creature.", "0: ...". A card's lines merge into one rule that
      # generates a LoyaltyAbility per line, in order, plus `def loyalty_abilities`. The
      # effects render like an activated ability's (EffectList#spell_source), so a target is
      # chosen when the ability is activated. "−X" abilities are not supported.
      class LoyaltyAbility < Data.define(:abilities)
        include Rule

        MINUS = "[−–-]"
        LINE = /\A(?<change>[+]\d+|#{MINUS}\d+|0): (?<effects>.+)\z/

        def self.parse(line)
          return unless (m = LINE.match(line))

          effect_list = parse_effects(m[:effects]) or return
          new(abilities: [[m[:change].sub(/#{MINUS}/, "-").delete("+").to_i, effect_list, m[:effects]]])
        end

        ADD_MANA = /\A(?<add>Add (?:\{[WUBRGC]\})+)\.(?: (?<rest>.+))?\z/

        # "+2: Add {R}{R}{R}. Exile ..." (Chandra, Flameshaper): a loyalty ability isn't a mana ability, so leading mana
        # is an ordinary mana addition unless the text explicitly grants retention.
        def self.parse_effects(text)
          return EffectList.parse(text) unless (m = ADD_MANA.match(text))

          return EffectList.parse(text) if m[:rest]&.start_with?("Until end of turn, you don't lose this mana")

          add = Effects::AddManaKeptUntilEndOfTurn.new(mana: ManaCost.parse(m[:add].delete_prefix("Add ")), keep_until_eot: false)
          rest = m[:rest] ? (EffectList.parse(m[:rest]) or return) : EffectList.new(effects: [])
          EffectList.new(effects: [add, *rest.effects])
        end

        def self.merge(rules) = [new(abilities: rules.flat_map(&:abilities))]

        def kinds = %i[planeswalker]

        def body_source
          classes = abilities.each_with_index.map { |(change, effects, text), index| ability_source(index + 1, change, effects, text) }
          names = abilities.each_index.map { "LoyaltyAbility#{_1 + 1}" }
          [*classes, *static_sources, "def loyalty_abilities = [#{names.join(', ')}]\n"].join("\n")
        end

        private

        # An effect that needs a card-level static ability (a temporary cost reduction) supplies the class through
        # `static_ability_source`/`static_ability_name`; the card lists it in `static_abilities`.
        def static_sources
          statics = abilities.flat_map { |(_, effect_list, _)| effect_list.effects.select { _1.respond_to?(:static_ability_source) } }.uniq
          return [] if statics.empty?

          [*statics.map(&:static_ability_source), "def static_abilities = super + [#{statics.map(&:static_ability_name).join(', ')}]\n"]
        end

        def ability_source(number, change, effect_list, text)
          lines = ["def loyalty_change = #{change}\n"]
          lines << "def description = #{text.inspect}\n" if text
          body = [*lines, effect_list.spell_source(this: "source")].join("\n")
          "class LoyaltyAbility#{number} < LoyaltyAbility\n#{body.gsub(/^(?=.)/, '  ')}end\n"
        end
      end
    end
  end
end
