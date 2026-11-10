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
      class LookAtTopCards < Data.define(:amount, :types, :counter_if_none)
        include Effect

        TYPE = /[A-Za-z]+/
        # "historic" is not a type: it means artifact, legendary or Saga (rule 700.6).
        HISTORIC = %w[Artifact Legendary Saga].freeze
        LINE = /\A[Ll]ook at the top (?<amount>\d+|\w+) cards? of your library\. You may reveal an? (?<types>#{TYPE}(?:, #{TYPE})*,? or #{TYPE}|#{TYPE}) card from among them and put it into your hand\. Put the rest on the bottom of your library in a random order\.?(?<counter> If you didn't put a card into your hand this way, put a \+1\/\+1 counter on ~\.?)?\z/

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(amount: Number.parse(m[:amount]), types: m[:types].split(/,? or |, /).flat_map { historic_or_type(_1) }, counter_if_none: !m[:counter].nil?)
        end

        def initialize(amount:, types:, counter_if_none: false) = super

        def self.historic_or_type(word) = word.casecmp?("historic") ? HISTORIC : [word.capitalize]

        def choice_base = "Magic::Choice::LookAtTopCards"
        def choice_class_name = "LookChoice"

        def choice_args
          args = ["amount: #{amount}", "filter: ->(card) { card.any_type?(#{types.map(&:inspect).join(', ')}) }"]
          args << "counter_on: #{THIS}" if counter_if_none
          args
        end
      end
    end
  end
end
