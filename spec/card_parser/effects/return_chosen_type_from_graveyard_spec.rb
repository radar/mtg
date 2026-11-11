# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Choose a creature type. Return all creature cards of the chosen type from your graveyard to the battlefield." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Typed Reunion {4}{B}
      Sorcery
      Choose a creature type. Return all creature cards of the chosen type from your graveyard to the battlefield.
    TEXT
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  it "returns every creature card of the chosen type from your graveyard, and nothing else" do
    2.times { p1.graveyard.add(Card("Llanowar Elves", owner: p1)) }
    p1.graveyard.add(Card("Grizzly Bears", owner: p1))
    spell = Card("Parsed Typed Reunion", owner: p1)
    p1.hand.add(spell)
    p1.add_mana(black: 5)

    p1.cast(card: spell) { _1.pay_mana(generic: { black: 4 }, black: 1) }
    game.stack.resolve!
    game.resolve_choice!(creature_type: "Elf")
    game.settle!

    expect(p1.creatures.map(&:name)).to eq(["Llanowar Elves", "Llanowar Elves"])
    expect(p1.graveyard.cards.map(&:name)).to include("Grizzly Bears")
    expect(p1.graveyard.cards.map(&:name)).not_to include("Llanowar Elves")
  end
end
