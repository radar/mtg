# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Search your library for a basic land card, put it onto the battlefield
      # tapped, then shuffle." / "...for up to two basic land cards, put them onto the
      # battlefield tapped, then shuffle." / "...for a Forest card, put it onto the
      # battlefield..." / "...for a creature card, reveal it, put it into your hand, then
      # shuffle." (Also as two sentences: "...for up to X basic land cards. Reveal those cards, put them
      # into your hand, then shuffle.") The search is a player choice, so the effects after it run when that
      # choice resolves.
      #
      # The card may be any card ("for a card"), a union ("an instant or sorcery card"), and
      # may carry a mana value limit ("a creature card with mana value 6 or greater").
      # "..., reveal it, then shuffle and put that card on top" puts it on top of the library
      # (`to_zone: :top`). "..., exile it, then shuffle" exiles it with the permanent (`to_zone: :exile_with_source`).
      #
      # "... for up to two basic land cards and/or Gate cards, ..." (Circuitous Route) takes cards of either kind
      # (`also`). "Search ... for a basic land card, put it onto the battlefield, then shuffle. If ~ was kicked,
      # instead search your library for two basic land cards, ..." (Grow from the Ashes) is one search whose amount
      # depends on the kicker (`kicked_amount`); both halves must be the same search but for the amount.
      class SearchLibrary < Data.define(:card, :amount, :tapped, :to_zone, :reveal, :mana_value, :or_flash, :toughness, :also, :kicked_amount)
        include Effect

        FILTERS = { "basic land" => "Filter[:basic_lands]", "land" => "Filter[:lands]", "creature" => "Filter[:creatures]" }.freeze
        WORD = "basic land|land|creature|artifact|enchantment|instant|sorcery|planeswalker|(?-i:[A-Z][a-z]+)"
        COMPARISONS = { "or greater" => ">=", "or less" => "<=" }.freeze
        KICKED = /\A(?<plain>Search your library .+?, then shuffle)\. If ~ was kicked, instead s(?<kicked>earch your library .+?, then shuffle)\.?\z/i
        LINE = /\ASearch your library for (?<upto>up to )?(?<amount>\d+|\w+) (?:(?<card>(?:basic )?(?:#{WORD})(?:, (?:#{WORD}))*(?:,? or (?:#{WORD}))?) )?cards?(?: and\/or (?<also>(?:basic )?(?:#{WORD})) cards)?(?: or an? card with (?<flash>flash))?(?: with mana value (?:(?<mv>\d+|\w+)(?: (?<cmp>or greater|or less))?|less than or equal to your devotion to (?<devotion>white|blue|black|red|green)))?(?: with toughness (?<tough>\d+) (?<tcmp>or greater|or less))?(?:, |\. )(?<reveal>reveal (?:it|them|those cards), )?(?:(?:put (?:it|them|those cards|that card) (?:onto the battlefield(?<tapped> tapped)?|into your (?<hand>hand|graveyard))|(?<exile>exile it)), then shuffle|then shuffle and put (?:that card|those cards) (?<top>on top))\.?\z/i

        def self.parse(text)
          return parse_kicked(text) if KICKED.match?(text)
          return unless (m = LINE.match(text))
          # "for two basic land cards": a search for cards of a stated kind may find fewer, so it's "up to" anyway.
          return unless m[:upto] || m[:amount].match?(/\A(?:a|an|one|two|three|four|five)\z/i) || m[:amount].match?(/\A\d+\z/)

          to_zone = m[:top] ? :top : (m[:hand] ? m[:hand].downcase.to_sym : :battlefield)
          # "..., exile it, then shuffle" (Hoarding Dragon): exiled with the permanent, for "the exiled card".
          to_zone = :exile_with_source if m[:exile]
          mana_value = "#{COMPARISONS.fetch(m[:cmp]&.downcase, '==')} #{Number.parse(m[:mv])}" if m[:mv]
          mana_value = "<= controller.devotion(:#{m[:devotion].downcase})" if m[:devotion]
          toughness = "#{COMPARISONS.fetch(m[:tcmp].downcase)} #{m[:tough]}" if m[:tough]
          new(card: m[:card]&.downcase, amount: Number.parse(m[:amount]), tapped: !m[:tapped].nil?,
              to_zone:, reveal: !m[:reveal].nil?, mana_value:, or_flash: !m[:flash].nil?, toughness:, also: m[:also]&.downcase)
        end

        def self.parse_kicked(text)
          m = KICKED.match(text)
          plain = parse(m[:plain])
          kicked = parse("S#{m[:kicked]}")
          return unless plain && kicked && plain.with(amount: kicked.amount) == kicked

          plain.with(kicked_amount: kicked.amount)
        end

        def initialize(card:, amount:, tapped:, to_zone: :battlefield, reveal: false, mana_value: nil, or_flash: false, toughness: nil,
                       also: nil, kicked_amount: nil) = super

        def kicked? = !kicked_amount.nil?

        def choice_base = "Magic::Choice::SearchLibrary"
        def choice_class_name = "SearchChoice"
        # Finding nothing (`skip_choice!`) still shuffles and runs the effects after the search.
        def rest_on_decline? = true

        def choice_args
          upto = kicked_amount ? "(#{THIS}.kicker_cost.paid? ? #{kicked_amount} : #{amount})" : amount
          args = ["to_zone: #{to_zone.inspect}", "enters_tapped: #{tapped}", "upto: #{upto}", "filter: #{filter}"]
          args << "reveal: true" if reveal
          args
        end

        private

        def filter
          return FILTERS[card] if mana_value.nil? && toughness.nil? && !or_flash && !also && FILTERS.key?(card)

          conditions = []
          conditions << (or_flash ? "(#{type_check} || card.flash?)" : type_check) if card
          conditions[-1] = "(#{conditions[-1]} || #{type_check(also)})" if card && also
          conditions << "card.mana_value #{mana_value}" if mana_value
          conditions << "card.respond_to?(:base_toughness) && card.base_toughness #{toughness}" if toughness
          "->(card) { #{conditions.empty? ? 'true' : conditions.join(' && ')} }"
        end

        # "instant or sorcery" -> card.any_type?("Instant", "Sorcery")
        def type_check(card = self.card)
          basic = card.start_with?("basic ")
          types = card.delete_prefix("basic ").split(/,? or |, /).map { _1.split.map(&:capitalize).join(" ").inspect }
          check = "card.any_type?(#{types.join(', ')})"
          basic ? "card.basic_land? && #{check}" : check
        end
      end
    end
  end
end
