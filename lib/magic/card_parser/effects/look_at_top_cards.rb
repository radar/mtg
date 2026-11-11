# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Look at the top four cards of your library. You may reveal an Elf, Swamp, or Forest
      # card from among them and put it into your hand. Put the rest on the bottom of your
      # library in a random order." The pick is a player choice (Choice::LookAtTopCards), so
      # the effects after it run when that choice resolves.
      #
      # A trailing "If you didn't put a card into your hand this way, put a +1/+1 counter on ~."
      # (Rosecot Knight) puts the counter on the source when nothing was taken.
      #
      # The card may be qualified: "a creature card with power 2 or less" (Squad Rallier), "a creature card with mana
      # value less than or equal to the number of lands you control" (any `Count`, read as the choice is made: Loot,
      # Exuberant Explorer); and it may go "onto the battlefield" instead of into your hand.
      class LookAtTopCards < Data.define(:amount, :types, :counter_if_none, :with, :destination)
        include Effect

        TYPE = /[A-Za-z]+/
        # "historic" is not a type: it means artifact, legendary or Saga (rule 700.6).
        HISTORIC = %w[Artifact Legendary Saga].freeze
        # A card in the library has its printed power and toughness only.
        STATS = { "power" => "base_power", "toughness" => "base_toughness", "mana value" => "mana_value" }.freeze
        WITH_STAT = /\A(?<stat>#{STATS.keys.join('|')}) (?:(?<n>\d+) or (?<cmp>less|greater)|(?<cmp2>less|greater) than or equal to (?<what>.+))\z/
        LINE = /\A[Ll]ook at the top (?<amount>\d+|\w+) cards? of your library\. You may reveal an? (?<types>#{TYPE}(?:, #{TYPE})*,? or #{TYPE}|#{TYPE}) card(?: with (?<with>[^.]+?))? from among them and put it (?<dest>into your hand|onto the battlefield)\. Put the rest on the bottom(?: of your library)? in a random order\.?(?<counter> If you didn't put a card into your hand this way, put a \+1\/\+1 counter on ~\.?)?\z/

        def self.parse(text)
          return unless (m = LINE.match(text))

          with = nil
          if m[:with]
            return unless (w = WITH_STAT.match(m[:with]))

            amount = w[:n] || Count.parse(w[:what], this: THIS) or return
            with = "card.#{STATS.fetch(w[:stat])} #{(w[:cmp] || w[:cmp2]) == 'less' ? '<=' : '>='} #{amount}"
          end

          new(amount: Number.parse(m[:amount]), types: m[:types].split(/,? or |, /).flat_map { historic_or_type(_1) },
              counter_if_none: !m[:counter].nil?, with:, destination: m[:dest] == "onto the battlefield" ? :battlefield : :hand)
        end

        def initialize(amount:, types:, counter_if_none: false, with: nil, destination: :hand) = super

        def self.historic_or_type(word) = word.casecmp?("historic") ? HISTORIC : [word.capitalize]

        def choice_base = "Magic::Choice::LookAtTopCards"
        def choice_class_name = "LookChoice"

        def choice_args
          filter = "card.any_type?(#{types.map(&:inspect).join(', ')})"
          filter += " && #{with}" if with
          args = ["amount: #{amount}", "filter: ->(card) { #{filter} }"]
          args << "counter_on: #{THIS}" if counter_if_none
          args << "to: :battlefield" if destination == :battlefield
          args
        end
      end
    end
  end
end
