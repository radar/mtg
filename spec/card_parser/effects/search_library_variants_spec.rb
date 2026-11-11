# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Search your library variants" do
  include_context "two player game"
  include CardParserHelpers

  before { go_to_main_phase! }

  describe "Search your library for up to two basic land cards and/or Gate cards, put them onto the battlefield tapped, then shuffle." do
    let(:text) do
      "Parsed Route {3}{G}\nSorcery\n" \
        "Search your library for up to two basic land cards and/or Gate cards, put them onto the battlefield tapped, then shuffle.\n"
    end
    let!(:card_class) { load_card(text) }
    let(:gate) { Card("Selesnya Guildgate", owner: p1) }
    let(:creature) { Card("Grizzly Bears", owner: p1) }

    def cast_it
      p1.library.add(gate)
      p1.library.add(creature)
      card = Card("Parsed Route", owner: p1)
      p1.hand.add(card)
      p1.add_mana(green: 4)
      p1.cast(card:) { _1.pay_mana(green: 1, generic: { green: 3 }) }
      game.stack.resolve!
    end

    it "is supported" do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
    end

    it "finds basic lands and Gates, not other cards, and puts them onto the battlefield tapped" do
      cast_it
      choice = game.choices.first

      expect(choice.choices).to include(gate)
      expect(choice.choices).not_to include(creature)

      forest = p1.library.cards.find { _1.name == "Forest" }
      game.resolve_choice!(targets: [gate, forest])

      lands = p1.permanents.select { %w[Selesnya\ Guildgate Forest].include?(_1.name) }
      expect(lands.map(&:name)).to contain_exactly("Selesnya Guildgate", "Forest")
      expect(lands).to all(be_tapped)
    end
  end

  describe "Kicker {2} / Search ... a basic land card ... If ~ was kicked, instead search ... two basic land cards ..." do
    let(:text) do
      "Parsed Ashes {2}{G}\nSorcery\nKicker {2}\n" \
        "Search your library for a basic land card, put it onto the battlefield, then shuffle. " \
        "If this spell was kicked, instead search your library for two basic land cards, put them onto the battlefield, then shuffle.\n"
    end
    let!(:card_class) { load_card(text) }

    def cast_it(kicked:)
      card = Card("Parsed Ashes", owner: p1)
      p1.hand.add(card)
      p1.add_mana(green: kicked ? 5 : 3)
      p1.cast(card:) do |a|
        a.pay_mana(green: 1, generic: { green: 2 })
        a.pay_kicker(generic: { green: 2 }) if kicked
      end
      game.stack.resolve!
      game.choices.first
    end

    it "is supported" do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
    end

    it "finds one untapped basic land unkicked" do
      choice = cast_it(kicked: false)
      forests = p1.library.cards.select { _1.name == "Forest" }.first(2)

      expect { game.resolve_choice!(targets: forests) }.to raise_error(StandardError)

      game.resolve_choice!(targets: forests.first(1))
      expect(choice).to be_a(Magic::Choice::SearchLibrary)
      expect(p1.lands.map(&:name)).to eq(["Forest"])
      expect(p1.lands.first).not_to be_tapped
    end

    it "finds two basic lands when kicked" do
      cast_it(kicked: true)
      forests = p1.library.cards.select { _1.name == "Forest" }.first(2)
      game.resolve_choice!(targets: forests)

      expect(p1.lands.map(&:name)).to eq(%w[Forest Forest])
    end
  end
end
