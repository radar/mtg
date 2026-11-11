# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Choose a creature type. Draw a card for each permanent you control of that type." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Typed Harmony {4}{U}
      Sorcery
      Choose a creature type. Draw a card for each permanent you control of that type.
    TEXT
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  it "draws a card for each permanent you control of the chosen type" do
    ResolvePermanent("Llanowar Elves", owner: p1)
    ResolvePermanent("Llanowar Elves", owner: p1)
    ResolvePermanent("Grizzly Bears", owner: p1)
    ResolvePermanent("Llanowar Elves", owner: p2)
    spell = Card("Parsed Typed Harmony", owner: p1)
    p1.hand.add(spell)
    p1.add_mana(blue: 5)
    hand_size = p1.hand.cards.size - 1

    p1.cast(card: spell) { _1.pay_mana(generic: { blue: 4 }, blue: 1) }
    game.stack.resolve!
    game.resolve_choice!(creature_type: "Elf")

    expect(p1.hand.cards.size).to eq(hand_size + 2)
  end
end
